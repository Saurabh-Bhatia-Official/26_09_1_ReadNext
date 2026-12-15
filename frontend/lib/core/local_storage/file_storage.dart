import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class LocalFileStorage {
  LocalFileStorage._();

  static Database? _webBlobDb;
  static Directory? _nativeRoot;
  static Future<void>? _initFuture;

  static Future<void> ensureInitialized() {
    if ((kIsWeb && _webBlobDb != null) || (!kIsWeb && _nativeRoot != null)) {
      return Future.value();
    }
    return _initFuture ??= _initInternal();
  }

  static Future<void> _initInternal() async {
    try {
      if (kIsWeb) {
        _webBlobDb ??= await openDatabase(
          'readnext_blobs.db',
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE IF NOT EXISTS blobs (storage_key TEXT PRIMARY KEY, bytes BLOB NOT NULL, updated_at INTEGER NOT NULL)',
            );
          },
        );
      } else {
        _nativeRoot ??= await _resolveNativeRoot();
      }
    } finally {
      _initFuture = null;
    }
  }

  static Future<Directory> _resolveNativeRoot() async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docsDir.path, 'ReadNext', 'files'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      final tempDir = Directory(p.join(Directory.systemTemp.path, 'readnext_files'));
      if (!await tempDir.exists()) {
        await tempDir.create(recursive: true);
      }
      return tempDir;
    }
  }

  static Future<String?> saveBytes(String storageKey, Uint8List bytes) async {
    await ensureInitialized();
    final safeKey = storageKey.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (kIsWeb) {
      await _webBlobDb!.insert(
        'blobs',
        {
          'storage_key': safeKey,
          'bytes': bytes,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return 'web://$safeKey';
    }
    final file = File(p.join(_nativeRoot!.path, safeKey));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static Future<Uint8List?> readBytes(String storageKey, {String? localPath}) async {
    await ensureInitialized();
    final safeKey = storageKey.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (kIsWeb) {
      final rows = await _webBlobDb!.query(
        'blobs',
        columns: ['bytes'],
        where: 'storage_key = ?',
        whereArgs: [safeKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final raw = rows.first['bytes'];
      if (raw is Uint8List) return raw;
      if (raw is List<int>) return Uint8List.fromList(raw);
      return null;
    }
    if (localPath != null && localPath.isNotEmpty) {
      final explicit = File(localPath);
      if (await explicit.exists()) {
        return explicit.readAsBytes();
      }
    }
    final file = File(p.join(_nativeRoot!.path, safeKey));
    if (await file.exists()) {
      return file.readAsBytes();
    }
    return null;
  }

  static Future<void> deleteBytes(String storageKey, {String? localPath}) async {
    await ensureInitialized();
    final safeKey = storageKey.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (kIsWeb) {
      await _webBlobDb!.delete('blobs', where: 'storage_key = ?', whereArgs: [safeKey]);
      return;
    }
    if (localPath != null && localPath.isNotEmpty) {
      final f = File(localPath);
      if (await f.exists()) await f.delete();
    }
    final file = File(p.join(_nativeRoot!.path, safeKey));
    if (await file.exists()) await file.delete();
  }

  static Future<String> resolveExportPath(String fileName) async {
    await ensureInitialized();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (kIsWeb) return 'web://exports/$safeName';
    final exportDir = Directory(p.join(_nativeRoot!.parent.path, 'exports'));
    if (!await exportDir.exists()) await exportDir.create(recursive: true);
    return p.join(exportDir.path, safeName);
  }
}
