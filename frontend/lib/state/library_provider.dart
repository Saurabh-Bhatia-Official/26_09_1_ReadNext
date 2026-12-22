import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/services/pdf_text_extractor.dart';
import '../data/models/app_models.dart';
import '../data/repositories/library_repository.dart';
import '../services/file_service.dart';
import '../services/library_service.dart';
import 'backend_providers.dart';

class LibrarySearchHit {
  final LibraryItem item;
  final String? snippet;
  final String matchSource; // 'filename', 'folder', 'tag', 'text'

  const LibrarySearchHit({
    required this.item,
    this.snippet,
    required this.matchSource,
  });
}

class LibraryState {
  final bool isLoading;
  final List<LibraryFolder> folders;
  final List<LibraryTag> tags;
  final List<LibraryItem> items;
  final Map<String, String> textIndex;
  final String? error;

  const LibraryState({
    this.isLoading = false,
    this.folders = const [],
    this.tags = const [],
    this.items = const [],
    this.textIndex = const {},
    this.error,
  });

  List<LibraryItem> get activeItems {
    final active = items.where((i) => !i.isTrashed).toList();
    active.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.addedAt.compareTo(a.addedAt);
    });
    return List.unmodifiable(active);
  }

  List<LibraryItem> get favoriteItems =>
      activeItems.where((i) => i.isFavorite).toList(growable: false);

  List<LibraryItem> get pinnedItems =>
      activeItems.where((i) => i.isPinned).toList(growable: false);

  List<LibraryItem> get recentItems {
    final recent = activeItems
        .where((i) => i.lastOpenedAt != null && i.lastOpenedAt!.isNotEmpty)
        .toList();
    recent.sort((a, b) => (b.lastOpenedAt ?? '').compareTo(a.lastOpenedAt ?? ''));
    return List.unmodifiable(recent);
  }

  List<LibraryItem> get trashedItems =>
      items.where((i) => i.isTrashed).toList(growable: false);

  List<String> get allTags {
    final tagSet = <String>{for (final t in tags) t.name};
    for (final item in activeItems) {
      tagSet.addAll(item.tags);
    }
    final list = tagSet.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  int colorForTag(String tagName) {
    final lower = tagName.trim().toLowerCase();
    for (final tag in tags) {
      if (tag.name.toLowerCase() == lower) return tag.colorValue;
    }
    final hash = lower.codeUnits.fold<int>(0, (a, b) => a + b);
    const palette = LibraryNotifier.folderColors;
    return palette[hash % palette.length];
  }

  LibraryTag? tagByName(String name) {
    final lower = name.trim().toLowerCase();
    for (final t in tags) {
      if (t.name.toLowerCase() == lower) return t;
    }
    return null;
  }

  int get totalSizeBytes =>
      activeItems.fold(0, (sum, item) => sum + item.sizeBytes);

  LibraryFolder? folderById(String? id) {
    if (id == null) return null;
    for (final folder in folders) {
      if (folder.id == id) return folder;
    }
    return null;
  }

  List<LibraryItem> itemsInFolder(String? folderId) {
    if (folderId == null) return activeItems;
    return activeItems
        .where((i) => i.folderId == folderId)
        .toList(growable: false);
  }

  List<LibraryItem> itemsWithTag(String tag) {
    final lower = tag.trim().toLowerCase();
    return activeItems
        .where((i) => i.tags.any((t) => t.toLowerCase() == lower))
        .toList(growable: false);
  }

  int countInFolder(String folderId) =>
      activeItems.where((i) => i.folderId == folderId).length;

  LibraryItem? findByPathOrId({String? id, String? path, String? title}) {
    for (final item in activeItems) {
      if (id != null && item.id == id) return item;
      if (path != null && path.isNotEmpty && item.path == path) return item;
      if (title != null && title.isNotEmpty && item.title == title) return item;
    }
    return null;
  }

  LibraryState copyWith({
    bool? isLoading,
    List<LibraryFolder>? folders,
    List<LibraryTag>? tags,
    List<LibraryItem>? items,
    Map<String, String>? textIndex,
    String? error,
    bool clearError = false,
  }) {
    return LibraryState(
      isLoading: isLoading ?? this.isLoading,
      folders: folders ?? this.folders,
      tags: tags ?? this.tags,
      items: items ?? this.items,
      textIndex: textIndex ?? this.textIndex,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class LibraryNotifier extends Notifier<LibraryState> {
  static const List<int> folderColors = [
    0xFF2563EB,
    0xFF059669,
    0xFFD97706,
    0xFFDC2626,
    0xFF7C3AED,
    0xFF0891B2,
    0xFFDB2777,
    0xFF475569,
  ];

  static const Uuid _uuid = Uuid();
  bool _disposed = false;
  bool _seededInMemory = false;

  String? get _activeUserId => ref.read(activeUserIdProvider);
  LibraryRepository get _repo => ref.read(libraryRepoProvider);

  @override
  LibraryState build() {
    ref.onDispose(() => _disposed = true);
    ref.listen<String?>(activeUserIdProvider, (_, _) {
      Future<void>.microtask(load);
    });
    Future<void>.microtask(load);
    return const LibraryState(isLoading: true);
  }

  void _set(LibraryState next) {
    if (!_disposed) state = next;
  }

  Future<void> load() async {
    final userId = _activeUserId;
    if (userId != null) {
      try {
        await _loadFromRepository(userId);
        return;
      } catch (_) {
        // Fallback to preference storage in environments without sqflite plugins.
      }
    }

    var folders = await LibraryService.loadFolders();
    var tags = await LibraryService.loadTags();
    var items = await LibraryService.loadItems();
    var textIndex = await LibraryService.loadTextIndex();

    if (folders.isEmpty && items.isEmpty && !_seededInMemory) {
      final seeded = await LibraryService.isSeeded();
      if (!seeded) {
        final data = await LibraryService.seedDefaults();
        folders = data.folders;
        tags = data.tags;
        items = data.items;
        textIndex = data.textIndex;
        _seededInMemory = true;
        await LibraryService.saveFolders(folders);
        await LibraryService.saveTags(tags);
        await LibraryService.saveItems(items);
        await LibraryService.saveTextIndex(textIndex);
        await LibraryService.markSeeded();
      }
    }

    final purgeRes = await LibraryService.purgeExpiredTrash(items);
    if (purgeRes.purgedCount > 0) {
      items = purgeRes.items;
      await LibraryService.saveItems(items);
    }

    _set(
      LibraryState(
        isLoading: false,
        folders: folders,
        tags: tags,
        items: items,
        textIndex: textIndex,
      ),
    );
  }

  Future<void> _loadFromRepository(String userId) async {
    await _repo.purgeExpiredTrash(userId);
    final repoFolders = await _repo.listFolders(userId);
    final repoTags = await _repo.listTags(userId);
    final activeDocs = await _repo.listDocuments(userId, limit: 500);
    final trashedDocs = await _repo.listDocuments(
      userId,
      onlyTrash: true,
      limit: 200,
    );

    if (repoFolders.isEmpty && activeDocs.isEmpty && trashedDocs.isEmpty && !_seededInMemory) {
      final data = await LibraryService.seedDefaults();
      _seededInMemory = true;
      final folderIdMap = <String, String>{};
      for (final f in data.folders) {
        final saved = await _repo.saveFolder(
          userId: userId,
          id: f.id,
          name: f.name,
          color: f.colorValue,
        );
        folderIdMap[f.id] = saved.id;
      }
      final tagIdByName = <String, String>{};
      for (final t in data.tags) {
        final saved = await _repo.saveTag(
          userId: userId,
          id: t.id,
          name: t.name,
          category: t.category,
          color: t.colorValue,
        );
        tagIdByName[saved.name.toLowerCase()] = saved.id;
      }
      for (final item in data.items) {
        final bytes = await LibraryService.readItemBytes(item);
        if (bytes != null && bytes.isNotEmpty) {
          final doc = await _repo.importPdfBytes(
            userId: userId,
            fileName: item.title,
            bytes: bytes,
            pageCount: item.pageCount < 1 ? 1 : item.pageCount,
            title: item.title,
            folderId: item.folderId != null
                ? folderIdMap[item.folderId!]
                : null,
            extractedText: data.textIndex[item.id],
          );
          if (item.isFavorite || item.isPinned) {
            await _repo.updateDocument(
              doc.copyWith(isFavorite: item.isFavorite, isPinned: item.isPinned),
            );
          }
          final tids = item.tags
              .map((name) => tagIdByName[name.toLowerCase()])
              .whereType<String>()
              .toList();
          if (tids.isNotEmpty) {
            await _repo.setDocumentTags(doc, tids);
          }
        }
      }
      return _loadFromRepository(userId);
    }

    final tagNameById = {for (final t in repoTags) t.id: t.name};
    final allDocs = [...activeDocs, ...trashedDocs];
    final textIndex = <String, String>{};
    for (final doc in allDocs) {
      final idxText = await _repo.getDocumentTextIndex(doc.id);
      if (idxText.isNotEmpty) textIndex[doc.id] = idxText;
    }

    final mappedFolders = repoFolders
        .map(
          (f) => LibraryFolder(
            id: f.id,
            name: f.name,
            colorValue: f.color,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              f.createdAt,
            ).toIso8601String(),
          ),
        )
        .toList();

    final mappedTags = repoTags
        .map(
          (t) => LibraryTag(
            id: t.id,
            name: t.name,
            category: t.category,
            colorValue: t.color,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              t.createdAt,
            ).toIso8601String(),
          ),
        )
        .toList();

    final mappedItems = allDocs.map((d) {
      final tagNames = d.tagIds
          .map((id) => tagNameById[id])
          .whereType<String>()
          .toList();
      return LibraryItem(
        id: d.id,
        title: d.title,
        path: d.localPath,
        storageKey: d.storageKey,
        folderId: d.folderId,
        tags: tagNames,
        isFavorite: d.isFavorite,
        isPinned: d.isPinned,
        isTrashed: d.deletedAt != null,
        trashedAt: d.deletedAt != null
            ? DateTime.fromMillisecondsSinceEpoch(
                d.deletedAt!,
              ).toIso8601String()
            : null,
        addedAt: DateTime.fromMillisecondsSinceEpoch(
          d.createdAt,
        ).toIso8601String(),
        pageCount: d.pageCount,
        lastPage: d.lastPage,
        readingProgress: d.readingProgress,
        lastOpenedAt: d.lastOpenedAt != null
            ? DateTime.fromMillisecondsSinceEpoch(
                d.lastOpenedAt!,
              ).toIso8601String()
            : null,
        sizeBytes: d.fileSize,
        isSampleFallback: false,
      );
    }).toList();

    await LibraryService.saveFolders(mappedFolders);
    await LibraryService.saveTags(mappedTags);
    await LibraryService.saveItems(mappedItems);
    await LibraryService.saveTextIndex(textIndex);

    _set(
      LibraryState(
        isLoading: false,
        folders: mappedFolders,
        tags: mappedTags,
        items: mappedItems,
        textIndex: textIndex,
      ),
    );
  }

  void _notifySyncPending() {
    try {
      ref.read(syncServiceProvider).refreshPendingCount();
    } catch (_) {}
  }

  Future<void> _saveFolders(List<LibraryFolder> folders) async {
    _set(state.copyWith(folders: folders));
    await LibraryService.saveFolders(folders);
  }

  Future<void> _saveTags(List<LibraryTag> tags) async {
    _set(state.copyWith(tags: tags));
    await LibraryService.saveTags(tags);
  }

  Future<void> _saveItems(List<LibraryItem> items) async {
    _set(state.copyWith(items: items));
    await LibraryService.saveItems(items);
  }

  /// Adds PDFs picked from disk/browser into the library. Returns how many were added.
  Future<int> importDocuments({String? folderId}) async {
    final files = await FileService.pickMultiplePdfFilesWithData();
    if (files.isEmpty) return 0;
    return importPickedFiles(files, folderId: folderId);
  }

  Future<int> importPickedFiles(
    List<PickedPdfFile> files, {
    String? folderId,
  }) async {
    if (files.isEmpty) return 0;
    final userId = _activeUserId;
    final now = DateTime.now().toIso8601String();
    final existingPaths = state.items
        .map((i) => i.path)
        .whereType<String>()
        .toSet();
    final added = <LibraryItem>[];
    final updatedIndex = Map<String, String>.from(state.textIndex);

    for (final file in files) {
      if (file.path != null && existingPaths.contains(file.path)) continue;
      final pageCount = LibraryService.probePageCount(file.bytes);
      final extracted = LibraryService.extractPlainText(file.bytes);

      if (userId != null) {
        try {
          final doc = await _repo.importPdfBytes(
            userId: userId,
            fileName: file.name,
            bytes: file.bytes,
            pageCount: pageCount < 1 ? 1 : pageCount,
            folderId: folderId,
            extractedText: extracted,
          );
          if (extracted.isNotEmpty) updatedIndex[doc.id] = extracted;
          added.add(
            LibraryItem(
              id: doc.id,
              title: doc.title,
              path: doc.localPath ?? file.path,
              storageKey: doc.storageKey,
              folderId: doc.folderId,
              tags: const [],
              addedAt: now,
              pageCount: doc.pageCount,
              sizeBytes: doc.fileSize,
              isSampleFallback: false,
            ),
          );
          continue;
        } catch (_) {}
      }

      final id = _uuid.v4();
      final sKey =
          '${id}_${file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';
      final storedPath = await LibraryService.storeBytes(sKey, file.bytes);
      if (extracted.isNotEmpty) updatedIndex[id] = extracted;
      added.add(
        LibraryItem(
          id: id,
          title: file.name,
          path: file.path ?? storedPath,
          storageKey: sKey,
          folderId: folderId,
          tags: const [],
          addedAt: now,
          pageCount: pageCount,
          sizeBytes: file.bytes.length,
          isSampleFallback: false,
        ),
      );
    }

    if (added.isEmpty) return 0;
    _set(state.copyWith(textIndex: updatedIndex));
    await LibraryService.saveTextIndex(updatedIndex);
    await _saveItems([...added, ...state.items]);
    _notifySyncPending();
    return added.length;
  }

  /// Adds a bundled sample PDF as a new library document.
  Future<LibraryItem?> addSampleDocument({String? folderId}) async {
    try {
      final bytes = await FileService.loadSamplePdf();
      final index = state.items.length + 1;
      final title = 'Sample Document $index.pdf';
      final count = await importPickedFiles(
        [PickedPdfFile(name: title, path: null, bytes: bytes)],
        folderId: folderId,
      );
      if (count > 0) {
        final created = state.items.first;
        await addTag(created.id, 'sample');
        return state.items.firstWhere(
          (i) => i.id == created.id,
          orElse: () => created,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<LibraryFolder> createFolder(String name, {int? colorValue}) async {
    final clean = name.trim();
    final effectiveName = clean.isEmpty ? 'New Folder' : clean;
    final color =
        colorValue ?? folderColors[state.folders.length % folderColors.length];
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final saved = await _repo.saveFolder(
          userId: userId,
          name: effectiveName,
          color: color,
        );
        final folder = LibraryFolder(
          id: saved.id,
          name: saved.name,
          colorValue: saved.color,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            saved.createdAt,
          ).toIso8601String(),
        );
        await _saveFolders([...state.folders, folder]);
        _notifySyncPending();
        return folder;
      } catch (_) {}
    }

    final folder = LibraryFolder(
      id: _uuid.v4(),
      name: effectiveName,
      colorValue: color,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _saveFolders([...state.folders, folder]);
    return folder;
  }

  Future<void> renameFolder(String folderId, String name) async {
    await editFolder(folderId, name: name);
  }

  Future<void> editFolder(
    String folderId, {
    String? name,
    int? colorValue,
  }) async {
    final existing = state.folderById(folderId);
    if (existing == null) return;
    final nextName = (name ?? existing.name).trim();
    if (nextName.isEmpty) return;
    final nextColor = colorValue ?? existing.colorValue;

    final userId = _activeUserId;
    if (userId != null) {
      try {
        await _repo.saveFolder(
          userId: userId,
          id: folderId,
          name: nextName,
          color: nextColor,
        );
        _notifySyncPending();
      } catch (_) {}
    }

    await _saveFolders(
      state.folders
          .map(
            (f) => f.id == folderId
                ? f.copyWith(name: nextName, colorValue: nextColor)
                : f,
          )
          .toList(),
    );
  }

  Future<void> deleteFolder(String folderId) async {
    final userId = _activeUserId;
    if (userId != null) {
      try {
        await _repo.deleteFolder(userId, folderId);
        _notifySyncPending();
      } catch (_) {}
    }
    await _saveFolders(state.folders.where((f) => f.id != folderId).toList());
    await _saveItems(
      state.items
          .map((i) => i.folderId == folderId ? i.copyWith(clearFolder: true) : i)
          .toList(),
    );
  }

  Future<void> moveToFolder(String itemId, String? folderId) async {
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.updateDocument(
            folderId == null
                ? match.copyWith(clearFolder: true)
                : match.copyWith(folderId: folderId),
          );
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map(
            (i) => i.id == itemId
                ? (folderId == null
                    ? i.copyWith(clearFolder: true)
                    : i.copyWith(folderId: folderId))
                : i,
          )
          .toList(),
    );
  }

  Future<void> toggleFavorite(String itemId) async {
    final current = state.items.where((i) => i.id == itemId).firstOrNull;
    if (current == null) return;
    final nextFav = !current.isFavorite;
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.updateDocument(match.copyWith(isFavorite: nextFav));
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map((i) => i.id == itemId ? i.copyWith(isFavorite: nextFav) : i)
          .toList(),
    );
  }

  Future<void> togglePin(String itemId) async {
    final current = state.items.where((i) => i.id == itemId).firstOrNull;
    if (current == null) return;
    final nextPin = !current.isPinned;
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.updateDocument(match.copyWith(isPinned: nextPin));
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map((i) => i.id == itemId ? i.copyWith(isPinned: nextPin) : i)
          .toList(),
    );
  }

  Future<LibraryTag> createTag(
    String name, {
    String category = 'General',
    int? colorValue,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) {
      throw ArgumentError('Tag name cannot be empty');
    }
    final existing = state.tagByName(clean);
    final color =
        colorValue ??
        existing?.colorValue ??
        folderColors[state.tags.length % folderColors.length];
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final saved = await _repo.saveTag(
          userId: userId,
          id: existing?.id,
          name: clean,
          category: category,
          color: color,
        );
        final tag = LibraryTag(
          id: saved.id,
          name: saved.name,
          category: saved.category,
          colorValue: saved.color,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            saved.createdAt,
          ).toIso8601String(),
        );
        final nextTags = [
          ...state.tags.where((t) => t.id != tag.id),
          tag,
        ];
        await _saveTags(nextTags);
        _notifySyncPending();
        return tag;
      } catch (_) {}
    }
    final tag = existing?.copyWith(category: category, colorValue: color) ??
        LibraryTag(
          id: _uuid.v4(),
          name: clean,
          category: category,
          colorValue: color,
          createdAt: DateTime.now().toIso8601String(),
        );
    final nextTags = [...state.tags.where((t) => t.id != tag.id), tag];
    await _saveTags(nextTags);
    return tag;
  }

  Future<void> addTag(
    String itemId,
    String tag, {
    int? colorValue,
    String category = 'General',
  }) async {
    final clean = tag.trim();
    if (clean.isEmpty) return;
    final tagObj = await createTag(
      clean,
      category: category,
      colorValue: colorValue,
    );
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null && !match.tagIds.contains(tagObj.id)) {
          await _repo.setDocumentTags(match, [...match.tagIds, tagObj.id]);
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items.map((i) {
        if (i.id != itemId) return i;
        if (i.tags.any((t) => t.toLowerCase() == clean.toLowerCase())) return i;
        return i.copyWith(tags: [...i.tags, tagObj.name]);
      }).toList(),
    );
  }

  Future<void> removeTag(String itemId, String tag) async {
    final tagObj = state.tagByName(tag);
    final userId = _activeUserId;
    if (userId != null && tagObj != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.setDocumentTags(
            match,
            match.tagIds.where((id) => id != tagObj.id).toList(),
          );
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map(
            (i) => i.id == itemId
                ? i.copyWith(
                    tags: i.tags
                        .where((t) => t.toLowerCase() != tag.toLowerCase())
                        .toList(),
                  )
                : i,
          )
          .toList(),
    );
  }

  Future<void> trashItem(String itemId) async {
    final now = DateTime.now().toIso8601String();
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.softDeleteDocument(match);
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map(
            (i) => i.id == itemId ? i.copyWith(isTrashed: true, trashedAt: now) : i,
          )
          .toList(),
    );
  }

  Future<void> restoreItem(String itemId) async {
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final trashed = await _repo.listDocuments(
          userId,
          onlyTrash: true,
          limit: 200,
        );
        final match = trashed.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.restoreDocument(match);
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map(
            (i) => i.id == itemId
                ? i.copyWith(isTrashed: false, clearTrashedAt: true)
                : i,
          )
          .toList(),
    );
  }

  Future<void> deleteForever(String itemId) async {
    final item = state.items.where((i) => i.id == itemId).firstOrNull;
    if (item != null) {
      await LibraryService.deleteItemBytes(item);
    }
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final trashed = await _repo.listDocuments(
          userId,
          onlyTrash: true,
          limit: 200,
        );
        final match = trashed.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.permanentDeleteDocument(match);
          _notifySyncPending();
        }
      } catch (_) {}
    }
    final nextIndex = Map<String, String>.from(state.textIndex)..remove(itemId);
    _set(state.copyWith(textIndex: nextIndex));
    await LibraryService.saveTextIndex(nextIndex);
    await _saveItems(state.items.where((i) => i.id != itemId).toList());
  }

  Future<void> emptyTrash() async {
    for (final item in state.trashedItems) {
      await LibraryService.deleteItemBytes(item);
    }
    final userId = _activeUserId;
    if (userId != null) {
      try {
        await _repo.emptyTrash(userId);
        _notifySyncPending();
      } catch (_) {}
    }
    await _saveItems(state.items.where((i) => !i.isTrashed).toList());
  }

  Future<int> purgeExpiredTrash() async {
    final userId = _activeUserId;
    int purged = 0;
    if (userId != null) {
      try {
        purged = await _repo.purgeExpiredTrash(userId);
      } catch (_) {}
    }
    final res = await LibraryService.purgeExpiredTrash(state.items);
    if (res.purgedCount > 0) {
      await _saveItems(res.items);
    }
    return purged > 0 ? purged : res.purgedCount;
  }

  Future<void> updateTitle(String itemId, String title) =>
      renameDocument(itemId, title);

  Future<void> renameDocument(String itemId, String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.updateDocument(match.copyWith(title: clean));
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map((i) => i.id == itemId ? i.copyWith(title: clean) : i)
          .toList(),
    );
  }

  Future<LibraryItem?> duplicateDocument(String itemId) async {
    final source = state.items.where((i) => i.id == itemId).firstOrNull;
    if (source == null) return null;
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          final copy = await _repo.duplicateDocument(match);
          final text = state.textIndex[itemId];
          final nextIndex = Map<String, String>.from(state.textIndex);
          if (text != null && text.isNotEmpty) {
            nextIndex[copy.id] = text;
            _set(state.copyWith(textIndex: nextIndex));
            await LibraryService.saveTextIndex(nextIndex);
          }
          final copyItem = LibraryItem(
            id: copy.id,
            title: copy.title,
            path: copy.localPath,
            storageKey: copy.storageKey,
            folderId: copy.folderId,
            tags: source.tags,
            isFavorite: false,
            isPinned: false,
            addedAt: DateTime.fromMillisecondsSinceEpoch(
              copy.createdAt,
            ).toIso8601String(),
            pageCount: copy.pageCount,
            sizeBytes: copy.fileSize,
          );
          await _saveItems([copyItem, ...state.items]);
          _notifySyncPending();
          return copyItem;
        }
      } catch (_) {}
    }

    final bytes = await LibraryService.readItemBytes(source);
    final newId = _uuid.v4();
    final copyTitle = source.title.endsWith(' (Copy)')
        ? source.title
        : '${source.title} (Copy)';
    final newKey =
        '${newId}_${copyTitle.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';
    String? newPath;
    if (bytes != null && bytes.isNotEmpty) {
      newPath = await LibraryService.storeBytes(newKey, bytes);
    }
    final copyItem = LibraryItem(
      id: newId,
      title: copyTitle,
      path: newPath ?? source.path,
      storageKey: newKey,
      folderId: source.folderId,
      tags: List<String>.from(source.tags),
      addedAt: DateTime.now().toIso8601String(),
      pageCount: source.pageCount,
      sizeBytes: bytes?.length ?? source.sizeBytes,
    );
    final text = state.textIndex[itemId];
    if (text != null && text.isNotEmpty) {
      final nextIndex = Map<String, String>.from(state.textIndex)
        ..[newId] = text;
      _set(state.copyWith(textIndex: nextIndex));
      await LibraryService.saveTextIndex(nextIndex);
    }
    await _saveItems([copyItem, ...state.items]);
    return copyItem;
  }

  Future<void> updateReadingPosition(
    String itemId, {
    required int page,
    required int totalPages,
  }) async {
    final safeTotal = totalPages < 1 ? 1 : totalPages;
    final safePage = page.clamp(1, safeTotal);
    final progress = (safePage / safeTotal).clamp(0.0, 1.0);
    final nowIso = DateTime.now().toIso8601String();
    final userId = _activeUserId;
    if (userId != null) {
      try {
        final docs = await _repo.listDocuments(userId, limit: 500);
        final match = docs.where((d) => d.id == itemId).firstOrNull;
        if (match != null) {
          await _repo.markOpened(match, safePage);
          await _repo.recordReadingActivity(
            userId,
            documentId: itemId,
            pagesDelta: 1,
            secondsDelta: 15,
          );
          _notifySyncPending();
        }
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map(
            (i) => i.id == itemId
                ? i.copyWith(
                    pageCount: safeTotal,
                    lastPage: safePage,
                    readingProgress: progress,
                    lastOpenedAt: nowIso,
                  )
                : i,
          )
          .toList(),
    );
  }

  Future<void> clearReadingHistory() async {
    final userId = _activeUserId;
    if (userId != null) {
      try {
        await _repo.clearRecentHistory(userId);
        _notifySyncPending();
      } catch (_) {}
    }
    await _saveItems(
      state.items
          .map((i) => i.copyWith(clearLastOpenedAt: true))
          .toList(),
    );
  }

  /// Searches library items across filename/title, folder name, tags, and
  /// offline extracted PDF text index (Modules 36 & 37).
  List<LibrarySearchHit> searchItems(String query) {
    final clean = query.trim();
    if (clean.isEmpty) {
      return state.activeItems
          .map((i) => LibrarySearchHit(item: i, matchSource: 'all'))
          .toList();
    }
    final lower = clean.toLowerCase();
    final hits = <LibrarySearchHit>[];
    for (final item in state.activeItems) {
      final folderName = state.folderById(item.folderId)?.name ?? '';
      final fullText = state.textIndex[item.id] ?? '';
      final textIdx = fullText.toLowerCase().indexOf(lower);

      if (item.title.toLowerCase().contains(lower) ||
          (item.path != null && item.path!.toLowerCase().contains(lower))) {
        hits.add(LibrarySearchHit(item: item, matchSource: 'filename'));
      } else if (item.tags.any((t) => t.toLowerCase().contains(lower))) {
        hits.add(LibrarySearchHit(item: item, matchSource: 'tag'));
      } else if (folderName.toLowerCase().contains(lower)) {
        hits.add(LibrarySearchHit(item: item, matchSource: 'folder'));
      } else if (textIdx >= 0) {
        final start = (textIdx - 35).clamp(0, fullText.length);
        final end = (textIdx + clean.length + 65).clamp(0, fullText.length);
        final raw = fullText
            .substring(start, end)
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        final snippet =
            '${start > 0 ? '...' : ''}$raw${end < fullText.length ? '...' : ''}';
        hits.add(
          LibrarySearchHit(
            item: item,
            snippet: snippet,
            matchSource: 'text',
          ),
        );
      }
    }
    return hits;
  }

  /// Indexes PDF bytes into the offline text index for search (Module 37).
  Future<void> indexBytesForItem(String itemId, Uint8List bytes) async {
    try {
      final parsed = PdfTextExtractor.parse(bytes);
      final text = parsed.fullText.trim();
      if (text.isEmpty) return;
      final nextIndex = Map<String, String>.from(state.textIndex)
        ..[itemId] = text;
      _set(state.copyWith(textIndex: nextIndex));
      await LibraryService.saveTextIndex(nextIndex);
      if (_activeUserId != null) {
        await _repo.updateDocumentTextIndex(itemId, text);
      }
    } catch (_) {}
  }

  // --- Per-Document Notes (Module 43) ---
  Future<List<DocumentNoteModel>> listNotesForDocument(String documentId) async {
    final userId = _activeUserId;
    if (userId == null) return const [];
    try {
      return await _repo.listDocumentNotes(userId, documentId);
    } catch (_) {
      return const [];
    }
  }

  Future<DocumentNoteModel?> saveNoteForDocument({
    String? id,
    required String documentId,
    int pageNumber = 1,
    required String title,
    required String content,
  }) async {
    final userId = _activeUserId;
    if (userId == null) return null;
    final note = await _repo.saveDocumentNote(
      userId: userId,
      id: id,
      documentId: documentId,
      pageNumber: pageNumber,
      title: title,
      content: content,
    );
    _notifySyncPending();
    return note;
  }

  Future<void> deleteNoteForDocument(String noteId) async {
    final userId = _activeUserId;
    if (userId == null) return;
    await _repo.deleteDocumentNote(userId, noteId);
    _notifySyncPending();
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, LibraryState>(
  LibraryNotifier.new,
);
