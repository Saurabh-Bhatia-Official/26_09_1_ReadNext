import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../data/repositories/library_repository.dart';
import '../config/app_config.dart';
import '../database/readnext_db.dart';
import '../local_storage/file_storage.dart';
import '../network/api_client.dart';
import '../services/pdf_text_extractor.dart';

class SyncStatusSnapshot {
  const SyncStatusSnapshot({
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
    this.lastSyncedAt,
    this.lastError,
    this.conflictCount = 0,
    this.fileSyncedCount = 0,
  });

  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final int? lastSyncedAt;
  final String? lastError;
  final int conflictCount;
  final int fileSyncedCount;

  SyncStatusSnapshot copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    int? lastSyncedAt,
    String? lastError,
    bool clearError = false,
    int? conflictCount,
    int? fileSyncedCount,
  }) =>
      SyncStatusSnapshot(
        isOnline: isOnline ?? this.isOnline,
        isSyncing: isSyncing ?? this.isSyncing,
        pendingCount: pendingCount ?? this.pendingCount,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastError: clearError ? null : (lastError ?? this.lastError),
        conflictCount: conflictCount ?? this.conflictCount,
        fileSyncedCount: fileSyncedCount ?? this.fileSyncedCount,
      );
}

class SyncService extends ChangeNotifier {
  SyncService({
    required this.apiClient,
    required this.repository,
    ReadNextDatabase? db,
  }) : _db = db ?? ReadNextDatabase.instance;

  final ApiClient apiClient;
  final LibraryRepository repository;
  final ReadNextDatabase _db;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _periodicTimer;
  String? _activeUserId;
  bool _isDemo = false;

  SyncStatusSnapshot _status = const SyncStatusSnapshot(
    isOnline: true,
    isSyncing: false,
    pendingCount: 0,
  );
  SyncStatusSnapshot get status => _status;

  Future<void> start(String userId, {required bool isDemo}) async {
    _activeUserId = userId;
    _isDemo = isDemo;
    await refreshPendingCount();
    final lastSyncedStr = await _db.getSyncState('last_synced_at_$userId');
    final lastSynced = lastSyncedStr != null ? int.tryParse(lastSyncedStr) : null;
    _status = _status.copyWith(lastSyncedAt: lastSynced);
    notifyListeners();

    await _checkConnectivityAndMaybeSync();
    try {
      _connSub?.cancel();
      _connSub = Connectivity().onConnectivityChanged.listen((results) async {
        final hasNet = results.any((r) => r != ConnectivityResult.none);
        final wasOffline = !_status.isOnline;
        _status = _status.copyWith(isOnline: hasNet);
        notifyListeners();
        if (hasNet && wasOffline && !_isDemo && apiClient.hasToken) {
          await syncNow();
        }
      });
    } catch (_) {}

    _periodicTimer?.cancel();
    _periodicTimer = Timer.periodic(AppConfig.syncInterval, (_) {
      if (!_isDemo && _status.isOnline && apiClient.hasToken && !_status.isSyncing) {
        syncNow();
      }
    });
  }

  void stop() {
    _connSub?.cancel();
    _periodicTimer?.cancel();
    _activeUserId = null;
  }

  Future<void> refreshPendingCount() async {
    final uid = _activeUserId;
    if (uid == null) return;
    final count = await repository.pendingOutboxCount(uid);
    _status = _status.copyWith(pendingCount: count);
    notifyListeners();
  }

  Future<void> _checkConnectivityAndMaybeSync() async {
    try {
      final results = await Connectivity().checkConnectivity();
      final hasNet = results.any((r) => r != ConnectivityResult.none);
      _status = _status.copyWith(isOnline: hasNet);
      notifyListeners();
      if (hasNet && !_isDemo && apiClient.hasToken) {
        await syncNow();
      }
    } catch (_) {}
  }

  Future<bool> syncNow() async {
    final uid = _activeUserId;
    if (uid == null) return false;
    if (_isDemo) {
      _status = _status.copyWith(lastError: 'Demo mode runs locally offline without cloud sync.');
      notifyListeners();
      return false;
    }
    if (!apiClient.hasToken) {
      _status = _status.copyWith(lastError: 'Offline local session — sign in with server connectivity to sync.');
      notifyListeners();
      return false;
    }
    if (_status.isSyncing) return false;

    _status = _status.copyWith(isSyncing: true, clearError: true);
    notifyListeners();

    try {
      final healthy = await apiClient.checkHealth();
      if (!healthy) {
        _status = _status.copyWith(
          isOnline: false,
          isSyncing: false,
          lastError: 'Backend server unreachable. Changes remain queued locally in SQLite.',
        );
        notifyListeners();
        return false;
      }
      _status = _status.copyWith(isOnline: true);

      // 1. Push outbox changes
      final outbox = await repository.pendingOutbox(uid);
      int conflicts = 0;
      if (outbox.isNotEmpty) {
        final changes = outbox.map((row) {
          return {
            'id': row['entity_id'],
            'entityType': row['entity_type'],
            'operation': row['operation'],
            'baseVersion': row['base_version'],
            'clientUpdatedAt': row['updated_at'],
            'payload': jsonDecode(row['payload_json'] as String),
          };
        }).toList();

        final pushRes = await apiClient.postJson('/sync/push', {'changes': changes});
        final data = pushRes['data'] as Map<String, dynamic>? ?? const {};
        final appliedIds = ((data['appliedIds'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList();
        conflicts = (data['conflictCount'] as num?)?.toInt() ?? 0;

        // Clear applied items and any conflicted items after accepting server-wins resolution on next pull
        final resolvedConflictIds = ((data['conflicts'] as List<dynamic>?) ?? const [])
            .map((c) => (c as Map<String, dynamic>)['entityId']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
        await repository.clearOutboxIds([...appliedIds, ...resolvedConflictIds], userId: uid);
      }

      // 2. Pull remote changes since last cursor
      final sinceStr = await _db.getSyncState('last_synced_at_$uid');
      final since = sinceStr != null ? int.tryParse(sinceStr) ?? 0 : 0;
      final pullRes = await apiClient.getJson('/sync/pull?since=$since');
      final pullData = pullRes['data'] as Map<String, dynamic>? ?? const {};
      await repository.applyRemotePull(uid, pullData);

      // 3. Synchronize actual PDF binaries separately from metadata
      int filesSynced = 0;
      final remoteFileDocIds = ((pullData['availableFileDocumentIds'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toSet();
      final localDocs = await repository.listDocuments(uid, limit: 500);
      for (final doc in localDocs) {
        final localBytes = await LocalFileStorage.readBytes(
          doc.storageKey,
          localPath: doc.localPath,
        );
        if (!remoteFileDocIds.contains(doc.id) && localBytes != null && localBytes.isNotEmpty) {
          try {
            await apiClient.postMultipartJson(
              '/v1/documents/${doc.id}/file',
              files: [(field: 'file', fileName: doc.fileName, bytes: localBytes)],
              fields: {if (doc.checksum != null) 'checksum': doc.checksum!},
            );
            filesSynced++;
          } catch (_) {}
        } else if (remoteFileDocIds.contains(doc.id) && (localBytes == null || localBytes.isEmpty)) {
          try {
            final downloaded = await apiClient.getBytes('/v1/documents/${doc.id}/file');
            if (downloaded.isNotEmpty) {
              final savedPath = await LocalFileStorage.saveBytes(doc.storageKey, downloaded);
              await repository.updateDocument(
                doc.copyWith(localPath: savedPath, fileSize: downloaded.length),
                queueSync: false,
              );
              try {
                final parsed = PdfTextExtractor.parse(downloaded);
                if (parsed.fullText.trim().isNotEmpty) {
                  await repository.updateDocumentTextIndex(doc.id, parsed.fullText);
                }
              } catch (_) {}
              filesSynced++;
            }
          } catch (_) {}
        }
      }

      final serverTs = (pullData['serverTimestamp'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
      await _db.setSyncState('last_synced_at_$uid', serverTs.toString());

      final remaining = await repository.pendingOutboxCount(uid);
      _status = _status.copyWith(
        isSyncing: false,
        pendingCount: remaining,
        lastSyncedAt: serverTs,
        conflictCount: conflicts,
        fileSyncedCount: filesSynced,
        clearError: true,
      );
      notifyListeners();
      return true;
    } catch (e) {
      final outbox = await repository.pendingOutbox(uid);
      for (final row in outbox) {
        await repository.markOutboxRetryError(row['id'] as String, e.toString());
      }
      _status = _status.copyWith(
        isSyncing: false,
        pendingCount: outbox.length,
        lastError: 'Sync failed: $e',
      );
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
