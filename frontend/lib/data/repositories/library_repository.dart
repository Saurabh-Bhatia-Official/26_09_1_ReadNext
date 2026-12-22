import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/app_models.dart';
import '../../core/database/readnext_db.dart';
import '../../core/local_storage/file_storage.dart';

class LibraryRepository {
  LibraryRepository({ReadNextDatabase? dbProvider})
    : _dbProvider = dbProvider ?? ReadNextDatabase.instance;

  final ReadNextDatabase _dbProvider;
  static const _uuid = Uuid();

  Future<Database> get _db => _dbProvider.database;

  // --- Folders ---
  Future<List<FolderModel>> listFolders(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'folders',
      where: 'user_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(_folderFromRow).toList();
  }

  Future<FolderModel> saveFolder({
    required String userId,
    String? id,
    String? parentId,
    required String name,
    int color = 0xFF2563EB,
    bool queueSync = true,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw Exception('Folder name cannot be empty');

    if (id != null) {
      final existing = await db.query(
        'folders',
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final nextVer = ((existing.first['version'] as int?) ?? 1) + 1;
        await db.update(
          'folders',
          {
            'name': cleanName,
            'parent_id': ?parentId,
            'color': color,
            'updated_at': now,
            'version': nextVer,
            'sync_status': 'PENDING',
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        final updated = _folderFromRow(
          (await db.query('folders', where: 'id = ?', whereArgs: [id])).first,
        );
        if (queueSync) {
          await _enqueueOutbox(
            userId,
            'folder',
            id,
            'UPSERT',
            updated.toSyncJson(),
            nextVer - 1,
          );
        }
        return updated;
      }
    }

    final folderId = id ?? _uuid.v4();
    final folder = FolderModel(
      id: folderId,
      userId: userId,
      parentId: parentId,
      name: cleanName,
      color: color,
      createdAt: now,
      updatedAt: now,
      version: 1,
      syncStatus: 'PENDING',
    );
    await db.insert('folders', {
      'id': folder.id,
      'user_id': userId,
      'parent_id': parentId,
      'name': cleanName,
      'color': color,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    });
    if (queueSync) {
      await _enqueueOutbox(
        userId,
        'folder',
        folderId,
        'UPSERT',
        folder.toSyncJson(),
        0,
      );
    }
    return folder;
  }

  Future<void> deleteFolder(
    String userId,
    String folderId, {
    bool queueSync = true,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await db.query(
      'folders',
      where: 'id = ? AND user_id = ?',
      whereArgs: [folderId, userId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final folderIds = <String>{folderId};
    var pending = <String>{folderId};
    while (pending.isNotEmpty) {
      final children = await db.query(
        'folders',
        columns: ['id'],
        where:
            'user_id = ? AND deleted_at IS NULL AND parent_id IN (${List.filled(pending.length, '?').join(',')})',
        whereArgs: [userId, ...pending],
      );
      pending = children
          .map((row) => row['id'] as String)
          .toSet()
          .difference(folderIds);
      folderIds.addAll(pending);
    }

    final idList = folderIds.toList();
    final docs = await db.query(
      'documents',
      where:
          'user_id = ? AND folder_id IN (${List.filled(idList.length, '?').join(',')})',
      whereArgs: [userId, ...idList],
    );
    for (final row in docs) {
      final tagRows = await db.query(
        'document_tags',
        columns: ['tag_id'],
        where: 'document_id = ?',
        whereArgs: [row['id']],
      );
      await updateDocument(
        _docFromRow(
          row,
          tagRows.map((tag) => tag['tag_id'] as String).toList(),
        ).copyWith(clearFolder: true),
      );
    }

    for (final id in idList) {
      final folder = await db.query(
        'folders',
        columns: ['version'],
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
        limit: 1,
      );
      if (folder.isEmpty) continue;
      final version = (folder.first['version'] as int?) ?? 1;
      await db.update(
        'folders',
        {
          'deleted_at': now,
          'updated_at': now,
          'version': version + 1,
          'sync_status': 'PENDING',
        },
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
      );
      if (queueSync) {
        await _enqueueOutbox(userId, 'folder', id, 'DELETE', {
          'id': id,
          'deletedAt': now,
        }, version);
      }
    }
  }

  // --- Documents ---
  Future<List<DocumentModel>> listDocuments(
    String userId, {
    String? folderId,
    bool onlyFavorites = false,
    bool onlyTrash = false,
    bool onlyRecent = false,
    String? tagId,
    String? query,
    int limit = 200,
    int offset = 0,
  }) async {
    final db = await _db;
    final where = <String>['d.user_id = ?'];
    final args = <Object?>[userId];

    if (onlyTrash) {
      where.add('d.deleted_at IS NOT NULL');
    } else {
      where.add('d.deleted_at IS NULL');
    }
    if (folderId != null && folderId.isNotEmpty) {
      where.add('d.folder_id = ?');
      args.add(folderId);
    }
    if (onlyFavorites) {
      where.add('d.is_favorite = 1');
    }
    if (onlyRecent) {
      where.add('d.last_opened_at IS NOT NULL');
    }
    if (tagId != null && tagId.isNotEmpty) {
      where.add(
        'EXISTS (SELECT 1 FROM document_tags dt WHERE dt.document_id = d.id AND dt.tag_id = ?)',
      );
      args.add(tagId);
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = '%${query.trim().toLowerCase()}%';
      where.add('''(
        LOWER(d.title) LIKE ? OR
        LOWER(d.file_name) LIKE ? OR
        EXISTS (SELECT 1 FROM folders f WHERE f.id = d.folder_id AND LOWER(f.name) LIKE ?) OR
        EXISTS (SELECT 1 FROM document_tags dt JOIN tags t ON t.id = dt.tag_id WHERE dt.document_id = d.id AND LOWER(t.name) LIKE ?) OR
        EXISTS (SELECT 1 FROM document_text_index idx WHERE idx.document_id = d.id AND LOWER(idx.extracted_text) LIKE ?)
      )''');
      args.addAll([q, q, q, q, q]);
    }

    final orderBy = onlyTrash
        ? 'd.deleted_at DESC'
        : onlyRecent
        ? 'd.last_opened_at DESC'
        : 'd.is_pinned DESC, d.updated_at DESC';

    final rows = await db.rawQuery(
      'SELECT d.* FROM documents d WHERE ${where.join(' AND ')} ORDER BY $orderBy LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );

    final docs = <DocumentModel>[];
    for (final row in rows) {
      final tagRows = await db.query(
        'document_tags',
        columns: ['tag_id'],
        where: 'document_id = ?',
        whereArgs: [row['id']],
      );
      final tagIds = tagRows.map((r) => r['tag_id'] as String).toList();
      docs.add(_docFromRow(row, tagIds));
    }
    return docs;
  }

  Future<DocumentModel> importPdfBytes({
    required String userId,
    required String fileName,
    required Uint8List bytes,
    required int pageCount,
    String? title,
    String? folderId,
    String? extractedText,
    bool isEncrypted = false,
    bool hasPassword = false,
    String? permissionsJson,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final checksum = sha256.convert(bytes).toString();
    final duplicates = await db.query(
      'documents',
      where: 'user_id = ? AND checksum = ?',
      whereArgs: [userId, checksum],
      limit: 1,
    );
    if (duplicates.isNotEmpty) {
      final row = duplicates.first;
      final tags = await db.query(
        'document_tags',
        columns: ['tag_id'],
        where: 'document_id = ?',
        whereArgs: [row['id']],
      );
      final existing = _docFromRow(
        row,
        tags.map((tag) => tag['tag_id'] as String).toList(),
      );
      final storageKey = existing.storageKey.isEmpty
          ? '${existing.id}_${existing.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}'
          : existing.storageKey;
      final storedBytes = await LocalFileStorage.readBytes(
        storageKey,
        localPath: existing.localPath,
      );
      if (storedBytes == null) {
        final localPath = await LocalFileStorage.saveBytes(storageKey, bytes);
        await db.update(
          'documents',
          {
            'storage_key': storageKey,
            'local_path': localPath,
            'file_size': bytes.length,
          },
          where: 'id = ?',
          whereArgs: [existing.id],
        );
      }
      if (extractedText != null && extractedText.trim().isNotEmpty) {
        await updateDocumentTextIndex(existing.id, extractedText);
      }
      final repairedRow = await db.query(
        'documents',
        where: 'id = ?',
        whereArgs: [existing.id],
        limit: 1,
      );
      return _docFromRow(
        repairedRow.first,
        tags.map((tag) => tag['tag_id'] as String).toList(),
      );
    }

    final id = _uuid.v4();
    final safeName = fileName.trim().isEmpty
        ? 'document_$id.pdf'
        : fileName.trim();
    final storageKey =
        '${id}_${safeName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';
    final localPath = await LocalFileStorage.saveBytes(storageKey, bytes);
    final docTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : safeName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');

    final doc = DocumentModel(
      id: id,
      userId: userId,
      folderId: folderId,
      title: docTitle,
      fileName: safeName,
      localPath: localPath,
      storageKey: storageKey,
      fileSize: bytes.length,
      pageCount: pageCount < 1 ? 1 : pageCount,
      checksum: checksum,
      isEncrypted: isEncrypted,
      hasPassword: hasPassword,
      permissionsJson: permissionsJson,
      createdAt: now,
      updatedAt: now,
      version: 1,
    );

    await db.insert('documents', {
      'id': doc.id,
      'user_id': userId,
      'folder_id': folderId,
      'title': doc.title,
      'file_name': doc.fileName,
      'local_path': localPath,
      'storage_key': storageKey,
      'file_size': doc.fileSize,
      'page_count': doc.pageCount,
      'checksum': checksum,
      'is_favorite': 0,
      'is_pinned': 0,
      'last_page': 1,
      'reading_progress': 0.0,
      'last_opened_at': now,
      'is_encrypted': isEncrypted ? 1 : 0,
      'has_password': hasPassword ? 1 : 0,
      'permissions_json': permissionsJson,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    });

    if (extractedText != null && extractedText.isNotEmpty) {
      await updateDocumentTextIndex(id, extractedText);
    }

    await recordOperation(
      userId: userId,
      documentId: id,
      operationType: 'IMPORT',
      inputSummary: 'Imported $safeName (${doc.pageCount} pages)',
      outputPath: localPath,
      outputSize: bytes.length,
    );
    await _enqueueOutbox(userId, 'document', id, 'UPSERT', doc.toSyncJson(), 0);
    return doc;
  }

  Future<void> updateDocumentTextIndex(
    String docId,
    String text, {
    String? ocrLanguage,
  }) async {
    final db = await _db;
    await db.insert('document_text_index', {
      'document_id': docId,
      'extracted_text': text,
      'ocr_language': ocrLanguage,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String> getDocumentTextIndex(String docId) async {
    final db = await _db;
    final rows = await db.query(
      'document_text_index',
      where: 'document_id = ?',
      whereArgs: [docId],
      limit: 1,
    );
    if (rows.isEmpty) return '';
    return rows.first['extracted_text'] as String? ?? '';
  }

  Future<void> updateDocument(
    DocumentModel doc, {
    bool queueSync = true,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextVer = doc.version + 1;
    final updated = doc.copyWith(
      updatedAt: now,
      version: nextVer,
      syncStatus: 'PENDING',
    );
    await db.update(
      'documents',
      {
        'folder_id': updated.folderId,
        'title': updated.title,
        'file_name': updated.fileName,
        'local_path': updated.localPath,
        'file_size': updated.fileSize,
        'page_count': updated.pageCount,
        'checksum': updated.checksum,
        'is_favorite': updated.isFavorite ? 1 : 0,
        'is_pinned': updated.isPinned ? 1 : 0,
        'last_page': updated.lastPage,
        'reading_progress': updated.readingProgress,
        'last_opened_at': updated.lastOpenedAt,
        'is_encrypted': updated.isEncrypted ? 1 : 0,
        'has_password': updated.hasPassword ? 1 : 0,
        'password_hint': updated.passwordHint,
        'permissions_json': updated.permissionsJson,
        'cloud_backed_up': updated.cloudBackedUp ? 1 : 0,
        'cloud_object_key': updated.cloudObjectKey,
        'updated_at': now,
        'deleted_at': updated.deletedAt,
        'version': nextVer,
        'sync_status': 'PENDING',
      },
      where: 'id = ?',
      whereArgs: [doc.id],
    );
    if (queueSync) {
      await _enqueueOutbox(
        doc.userId,
        'document',
        doc.id,
        'UPSERT',
        updated.toSyncJson(),
        doc.version,
      );
    }
  }

  Future<void> markOpened(DocumentModel doc, int page) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final safePage = page.clamp(1, doc.pageCount);
    final progress = doc.pageCount > 0
        ? (safePage / doc.pageCount).clamp(0.0, 1.0)
        : 0.0;
    final existing = await db.query(
      'documents',
      columns: ['version'],
      where: 'id = ?',
      whereArgs: [doc.id],
      limit: 1,
    );
    final prevVer = existing.isNotEmpty
        ? ((existing.first['version'] as int?) ?? doc.version)
        : doc.version;
    final nextVer = prevVer + 1;
    await db.update(
      'documents',
      {
        'last_page': safePage,
        'reading_progress': progress,
        'last_opened_at': now,
        'updated_at': now,
        'version': nextVer,
        'sync_status': 'PENDING',
      },
      where: 'id = ?',
      whereArgs: [doc.id],
    );
    final updated = doc.copyWith(
      lastPage: safePage,
      readingProgress: progress,
      lastOpenedAt: now,
      updatedAt: now,
      version: nextVer,
      syncStatus: 'PENDING',
    );
    await _enqueueOutbox(
      doc.userId,
      'document',
      doc.id,
      'UPSERT',
      updated.toSyncJson(),
      prevVer,
    );
  }

  Future<void> clearRecentHistory(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'documents',
      where: 'user_id = ? AND last_opened_at IS NOT NULL',
      whereArgs: [userId],
    );
    for (final row in rows) {
      final tagRows = await db.query(
        'document_tags',
        columns: ['tag_id'],
        where: 'document_id = ?',
        whereArgs: [row['id']],
      );
      final doc = _docFromRow(
        row,
        tagRows.map((tag) => tag['tag_id'] as String).toList(),
      );
      await updateDocument(doc.copyWith(clearLastOpenedAt: true));
    }
  }

  Future<DocumentModel> duplicateDocument(DocumentModel source) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final newId = _uuid.v4();
    final copyTitle = source.title.endsWith(' (Copy)')
        ? source.title
        : '${source.title} (Copy)';
    final copyFileName = source.fileName.toLowerCase().endsWith('.pdf')
        ? '${source.fileName.substring(0, source.fileName.length - 4)}_copy.pdf'
        : '${source.fileName}_copy.pdf';
    final newStorageKey =
        '${newId}_${copyFileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';

    String? newLocalPath;
    final bytes = await LocalFileStorage.readBytes(
      source.storageKey,
      localPath: source.localPath,
    );
    if (bytes != null && bytes.isNotEmpty) {
      newLocalPath = await LocalFileStorage.saveBytes(newStorageKey, bytes);
    }

    final copy = DocumentModel(
      id: newId,
      userId: source.userId,
      folderId: source.folderId,
      title: copyTitle,
      fileName: copyFileName,
      localPath: newLocalPath,
      storageKey: newStorageKey,
      fileSize: bytes?.length ?? source.fileSize,
      pageCount: source.pageCount,
      checksum: source.checksum,
      isFavorite: false,
      isPinned: false,
      lastPage: 1,
      readingProgress: 0.0,
      lastOpenedAt: null,
      isEncrypted: source.isEncrypted,
      hasPassword: source.hasPassword,
      passwordHint: source.passwordHint,
      permissionsJson: source.permissionsJson,
      tagIds: source.tagIds,
      createdAt: now,
      updatedAt: now,
      version: 1,
    );

    await db.insert('documents', {
      'id': copy.id,
      'user_id': copy.userId,
      'folder_id': copy.folderId,
      'title': copy.title,
      'file_name': copy.fileName,
      'local_path': newLocalPath,
      'storage_key': newStorageKey,
      'file_size': copy.fileSize,
      'page_count': copy.pageCount,
      'checksum': copy.checksum,
      'is_favorite': 0,
      'is_pinned': 0,
      'last_page': 1,
      'reading_progress': 0.0,
      'last_opened_at': null,
      'is_encrypted': copy.isEncrypted ? 1 : 0,
      'has_password': copy.hasPassword ? 1 : 0,
      'password_hint': copy.passwordHint,
      'permissions_json': copy.permissionsJson,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    });

    for (final tagId in source.tagIds) {
      await db.insert('document_tags', {
        'document_id': newId,
        'tag_id': tagId,
        'created_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    final indexedText = await getDocumentTextIndex(source.id);
    if (indexedText.isNotEmpty) {
      await updateDocumentTextIndex(newId, indexedText);
    }

    await recordOperation(
      userId: source.userId,
      documentId: newId,
      operationType: 'DUPLICATE',
      inputSummary: 'Duplicated ${source.title}',
      outputPath: newLocalPath,
      outputSize: copy.fileSize,
    );
    await _enqueueOutbox(
      source.userId,
      'document',
      newId,
      'UPSERT',
      copy.toSyncJson(),
      0,
    );
    return copy;
  }

  Future<int> purgeExpiredTrash(String userId) async {
    final db = await _db;
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    final expired = await db.query(
      'documents',
      where: 'user_id = ? AND deleted_at IS NOT NULL AND deleted_at < ?',
      whereArgs: [userId, cutoff],
    );
    for (final row in expired) {
      final doc = _docFromRow(row, const []);
      await permanentDeleteDocument(doc);
    }
    return expired.length;
  }

  Future<List<({DocumentModel document, String? snippet})>>
  searchWithSnippets(String userId, String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      final all = await listDocuments(userId);
      return all.map((d) => (document: d, snippet: null)).toList();
    }
    final docs = await listDocuments(userId, query: clean);
    final lower = clean.toLowerCase();
    final results = <({DocumentModel document, String? snippet})>[];
    for (final doc in docs) {
      final text = await getDocumentTextIndex(doc.id);
      String? snippet;
      final idx = text.toLowerCase().indexOf(lower);
      if (idx >= 0) {
        final start = (idx - 40).clamp(0, text.length);
        final end = (idx + clean.length + 70).clamp(0, text.length);
        final raw = text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim();
        snippet = '${start > 0 ? '...' : ''}$raw${end < text.length ? '...' : ''}';
      }
      results.add((document: doc, snippet: snippet));
    }
    return results;
  }

  Future<void> softDeleteDocument(DocumentModel doc) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await updateDocument(doc.copyWith(deletedAt: now));
  }

  Future<void> restoreDocument(DocumentModel doc) async {
    await updateDocument(doc.copyWith(clearDeleted: true));
  }

  Future<void> permanentDeleteDocument(DocumentModel doc) async {
    final db = await _db;
    await LocalFileStorage.deleteBytes(
      doc.storageKey,
      localPath: doc.localPath,
    );
    await db.delete('documents', where: 'id = ?', whereArgs: [doc.id]);
    await _enqueueOutbox(doc.userId, 'document', doc.id, 'DELETE', {
      'id': doc.id,
      'deletedAt': DateTime.now().millisecondsSinceEpoch,
    }, doc.version);
  }

  Future<void> emptyTrash(String userId) async {
    final trashed = await listDocuments(userId, onlyTrash: true);
    for (final doc in trashed) {
      await permanentDeleteDocument(doc);
    }
  }

  // --- Tags ---
  Future<List<TagModel>> listTags(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'tags',
      where: 'user_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'name ASC',
    );
    return rows.map(_tagFromRow).toList();
  }

  Future<TagModel> saveTag({
    required String userId,
    String? id,
    required String name,
    String category = 'General',
    int color = 0xFF2563EB,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanName = name.trim();
    final cleanCat = category.trim().isEmpty ? 'General' : category.trim();
    if (id != null) {
      final existing = await db.query(
        'tags',
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final prevVer = (existing.first['version'] as int?) ?? 1;
        final nextVer = prevVer + 1;
        await db.update(
          'tags',
          {
            'name': cleanName,
            'category': cleanCat,
            'color': color,
            'updated_at': now,
            'version': nextVer,
            'sync_status': 'PENDING',
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        final updated = _tagFromRow(
          (await db.query('tags', where: 'id = ?', whereArgs: [id])).first,
        );
        await _enqueueOutbox(
          userId,
          'tag',
          id,
          'UPSERT',
          updated.toSyncJson(),
          prevVer,
        );
        return updated;
      }
    }

    final tagId = id ?? _uuid.v4();
    final tag = TagModel(
      id: tagId,
      userId: userId,
      name: cleanName,
      category: cleanCat,
      color: color,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('tags', {
      'id': tag.id,
      'user_id': userId,
      'name': tag.name,
      'category': tag.category,
      'color': tag.color,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueOutbox(userId, 'tag', tagId, 'UPSERT', tag.toSyncJson(), 0);
    return tag;
  }

  Future<void> deleteTag(String userId, String tagId) async {
    final db = await _db;
    final existing = await db.query(
      'tags',
      columns: ['version'],
      where: 'id = ? AND user_id = ?',
      whereArgs: [tagId, userId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final prevVer = (existing.first['version'] as int?) ?? 1;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.delete('document_tags', where: 'tag_id = ?', whereArgs: [tagId]);
    await db.update(
      'tags',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': prevVer + 1,
        'sync_status': 'PENDING',
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: [tagId, userId],
    );
    await _enqueueOutbox(userId, 'tag', tagId, 'DELETE', {
      'id': tagId,
      'deletedAt': now,
    }, prevVer);
  }

  Future<void> setDocumentTags(DocumentModel doc, List<String> tagIds) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.delete(
      'document_tags',
      where: 'document_id = ?',
      whereArgs: [doc.id],
    );
    for (final t in tagIds) {
      await db.insert('document_tags', {
        'document_id': doc.id,
        'tag_id': t,
        'created_at': now,
      });
    }
    await updateDocument(doc.copyWith(tagIds: tagIds));
  }

  // --- Bookmarks ---
  Future<List<BookmarkModel>> listBookmarks(
    String userId,
    String documentId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'bookmarks',
      where: 'user_id = ? AND document_id = ? AND deleted_at IS NULL',
      whereArgs: [userId, documentId],
      orderBy: 'page_number ASC',
    );
    return rows.map(_bookmarkFromRow).toList();
  }

  Future<BookmarkModel> addBookmark({
    required String userId,
    required String documentId,
    required int pageNumber,
    required String title,
    String? note,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = _uuid.v4();
    final bm = BookmarkModel(
      id: id,
      userId: userId,
      documentId: documentId,
      pageNumber: pageNumber,
      title: title.trim(),
      note: note,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('bookmarks', {
      'id': id,
      'user_id': userId,
      'document_id': documentId,
      'page_number': pageNumber,
      'title': bm.title,
      'note': note,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    });
    await _enqueueOutbox(userId, 'bookmark', id, 'UPSERT', bm.toSyncJson(), 0);
    return bm;
  }

  Future<void> deleteBookmark(String userId, String bookmarkId) async {
    final db = await _db;
    final existing = await db.query(
      'bookmarks',
      columns: ['version', 'document_id'],
      where: 'id = ? AND user_id = ?',
      whereArgs: [bookmarkId, userId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final prevVer = (existing.first['version'] as int?) ?? 1;
    final docId = existing.first['document_id'] as String?;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'bookmarks',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': prevVer + 1,
        'sync_status': 'PENDING',
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: [bookmarkId, userId],
    );
    await _enqueueOutbox(userId, 'bookmark', bookmarkId, 'DELETE', {
      'id': bookmarkId,
      'documentId': docId,
      'deletedAt': now,
    }, prevVer);
  }

  // --- Annotations ---
  Future<List<AnnotationModel>> listAnnotations(
    String userId,
    String documentId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'annotations',
      where: 'user_id = ? AND document_id = ? AND deleted_at IS NULL',
      whereArgs: [userId, documentId],
      orderBy: 'page_number ASC, created_at ASC',
    );
    return rows.map(_annotationFromRow).toList();
  }

  Future<AnnotationModel> saveAnnotation({
    required String userId,
    String? id,
    required String documentId,
    required int pageNumber,
    required String type,
    int color = 0xFFFDE047,
    double strokeWidth = 2.5,
    String? boundsJson,
    String? pointsJson,
    String? content,
    String? author,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (id != null) {
      final existing = await db.query(
        'annotations',
        where: 'id = ? AND user_id = ? AND deleted_at IS NULL',
        whereArgs: [id, userId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final before = existing.first;
        final prevVer = (existing.first['version'] as int?) ?? 1;
        final nextVer = prevVer + 1;
        await db.update(
          'annotations',
          {
            'page_number': pageNumber,
            'type': type,
            'color': color,
            'stroke_width': strokeWidth,
            'bounds_json': boundsJson,
            'points_json': pointsJson,
            'content': content,
            'author': author,
            'updated_at': now,
            'version': nextVer,
            'sync_status': 'PENDING',
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        final updated = _annotationFromRow(
          (await db.query(
            'annotations',
            where: 'id = ?',
            whereArgs: [id],
          )).first,
        );
        await _enqueueOutbox(
          userId,
          'annotation',
          id,
          'UPSERT',
          updated.toSyncJson(),
          prevVer,
        );
        final after = (await db.query(
          'annotations',
          where: 'id = ?',
          whereArgs: [id],
        )).first;
        await _recordAnnotationHistory(userId, documentId, before, after);
        return updated;
      }
    }

    final annId = id ?? _uuid.v4();
    final ann = AnnotationModel(
      id: annId,
      userId: userId,
      documentId: documentId,
      pageNumber: pageNumber,
      type: type,
      color: color,
      strokeWidth: strokeWidth,
      boundsJson: boundsJson,
      pointsJson: pointsJson,
      content: content,
      author: author,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('annotations', {
      'id': annId,
      'user_id': userId,
      'document_id': documentId,
      'page_number': pageNumber,
      'type': type,
      'color': color,
      'stroke_width': strokeWidth,
      'bounds_json': boundsJson,
      'points_json': pointsJson,
      'content': content,
      'author': author,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueOutbox(
      userId,
      'annotation',
      annId,
      'UPSERT',
      ann.toSyncJson(),
      0,
    );
    final after = (await db.query(
      'annotations',
      where: 'id = ?',
      whereArgs: [annId],
    )).first;
    await _recordAnnotationHistory(userId, documentId, null, after);
    return ann;
  }

  Future<void> deleteAnnotation(String userId, String annotationId) async {
    final db = await _db;
    final existing = await db.query(
      'annotations',
      where: 'id = ? AND user_id = ? AND deleted_at IS NULL',
      whereArgs: [annotationId, userId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final before = existing.first;
    final prevVer = (before['version'] as int?) ?? 1;
    final docId = before['document_id'] as String;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'annotations',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': prevVer + 1,
        'sync_status': 'PENDING',
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: [annotationId, userId],
    );
    await _enqueueOutbox(userId, 'annotation', annotationId, 'DELETE', {
      'id': annotationId,
      'documentId': docId,
      'deletedAt': now,
    }, prevVer);
    await _recordAnnotationHistory(userId, docId, before, null);
  }

  Future<bool> undoAnnotation(String userId, String documentId) async {
    final db = await _db;
    final rows = await db.query(
      'annotation_history',
      where: 'user_id = ? AND document_id = ? AND is_undone = 0',
      whereArgs: [userId, documentId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final action = rows.first;
    await _restoreAnnotationSnapshot(
      userId,
      action['before_json'] as String?,
      action['after_json'] as String?,
    );
    await db.update(
      'annotation_history',
      {'is_undone': 1},
      where: 'id = ?',
      whereArgs: [action['id']],
    );
    return true;
  }

  Future<bool> redoAnnotation(String userId, String documentId) async {
    final db = await _db;
    final rows = await db.query(
      'annotation_history',
      where: 'user_id = ? AND document_id = ? AND is_undone = 1',
      whereArgs: [userId, documentId],
      orderBy: 'id ASC',
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final action = rows.first;
    await _restoreAnnotationSnapshot(
      userId,
      action['after_json'] as String?,
      action['before_json'] as String?,
    );
    await db.update(
      'annotation_history',
      {'is_undone': 0},
      where: 'id = ?',
      whereArgs: [action['id']],
    );
    return true;
  }

  Future<void> _recordAnnotationHistory(
    String userId,
    String documentId,
    Map<String, dynamic>? before,
    Map<String, dynamic>? after,
  ) async {
    final db = await _db;
    await db.delete(
      'annotation_history',
      where: 'user_id = ? AND document_id = ? AND is_undone = 1',
      whereArgs: [userId, documentId],
    );
    await db.insert('annotation_history', {
      'user_id': userId,
      'document_id': documentId,
      'before_json': before == null ? null : jsonEncode(before),
      'after_json': after == null ? null : jsonEncode(after),
      'is_undone': 0,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> _restoreAnnotationSnapshot(
    String userId,
    String? snapshotJson,
    String? currentSnapshotJson,
  ) async {
    final db = await _db;
    final current = currentSnapshotJson == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(currentSnapshotJson) as Map);
    final snapshot = snapshotJson == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(snapshotJson) as Map);
    final now = DateTime.now().millisecondsSinceEpoch;
    final annotationId = (snapshot ?? current)?['id'] as String;
    final currentRows = await db.query(
      'annotations',
      columns: ['version'],
      where: 'id = ? AND user_id = ?',
      whereArgs: [annotationId, userId],
      limit: 1,
    );
    final currentVersion = currentRows.isEmpty
        ? ((current?['version'] as int?) ?? 1)
        : ((currentRows.first['version'] as int?) ?? 1);

    if (snapshot == null) {
      await db.update(
        'annotations',
        {
          'deleted_at': now,
          'updated_at': now,
          'version': currentVersion + 1,
          'sync_status': 'PENDING',
        },
        where: 'id = ? AND user_id = ?',
        whereArgs: [annotationId, userId],
      );
      final documentId = current?['document_id'] as String;
      await _enqueueOutbox(userId, 'annotation', annotationId, 'DELETE', {
        'id': annotationId,
        'documentId': documentId,
        'deletedAt': now,
      }, currentVersion);
      return;
    }

    snapshot['updated_at'] = now;
    snapshot['version'] = currentVersion + 1;
    snapshot['sync_status'] = 'PENDING';
    await db.insert(
      'annotations',
      snapshot,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    final restored = _annotationFromRow(snapshot);
    await _enqueueOutbox(
      userId,
      'annotation',
      annotationId,
      'UPSERT',
      restored.toSyncJson(),
      currentVersion,
    );
  }

  Future<List<NoteModel>> listNotes(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'notes',
      where: 'user_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(_noteFromRow).toList();
  }

  Future<NoteModel> saveNote({
    required String userId,
    String? id,
    required String title,
    required String content,
  }) async {
    final db = await _db;
    final cleanTitle = title.trim();
    final cleanContent = content.trim();
    if (cleanTitle.isEmpty || cleanContent.isEmpty) {
      throw Exception('A note title and content are required.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = id == null
        ? const <Map<String, dynamic>>[]
        : await db.query(
            'notes',
            where: 'id = ? AND user_id = ? AND deleted_at IS NULL',
            whereArgs: [id, userId],
            limit: 1,
          );
    final note = NoteModel(
      id: existing.isEmpty ? (id ?? _uuid.v4()) : id!,
      userId: userId,
      title: cleanTitle,
      content: cleanContent,
      createdAt: existing.isEmpty ? now : existing.first['created_at'] as int,
      updatedAt: now,
    );
    await db.insert('notes', {
      'id': note.id,
      'user_id': userId,
      'title': note.title,
      'content': note.content,
      'created_at': note.createdAt,
      'updated_at': now,
      'deleted_at': null,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return note;
  }

  Future<void> deleteNote(String userId, String noteId) async {
    final db = await _db;
    await db.update(
      'notes',
      {'deleted_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ? AND user_id = ? AND deleted_at IS NULL',
      whereArgs: [noteId, userId],
    );
  }

  // --- Per-Document Notes (Synced) ---
  Future<List<DocumentNoteModel>> listDocumentNotes(
    String userId,
    String documentId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'document_notes',
      where: 'user_id = ? AND document_id = ? AND deleted_at IS NULL',
      whereArgs: [userId, documentId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(_docNoteFromRow).toList();
  }

  Future<DocumentNoteModel> saveDocumentNote({
    required String userId,
    String? id,
    required String documentId,
    int pageNumber = 1,
    required String title,
    required String content,
  }) async {
    final db = await _db;
    final cleanTitle = title.trim();
    final cleanContent = content.trim();
    if (cleanTitle.isEmpty || cleanContent.isEmpty) {
      throw Exception('Note title and content are required.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (id != null) {
      final existing = await db.query(
        'document_notes',
        where: 'id = ? AND user_id = ? AND deleted_at IS NULL',
        whereArgs: [id, userId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final prevVer = (existing.first['version'] as int?) ?? 1;
        final nextVer = prevVer + 1;
        await db.update(
          'document_notes',
          {
            'page_number': pageNumber < 1 ? 1 : pageNumber,
            'title': cleanTitle,
            'content': cleanContent,
            'updated_at': now,
            'version': nextVer,
            'sync_status': 'PENDING',
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        final updated = _docNoteFromRow(
          (await db.query('document_notes', where: 'id = ?', whereArgs: [id])).first,
        );
        await _enqueueOutbox(
          userId,
          'note',
          id,
          'UPSERT',
          updated.toSyncJson(),
          prevVer,
        );
        return updated;
      }
    }

    final noteId = id ?? _uuid.v4();
    final note = DocumentNoteModel(
      id: noteId,
      userId: userId,
      documentId: documentId,
      pageNumber: pageNumber < 1 ? 1 : pageNumber,
      title: cleanTitle,
      content: cleanContent,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('document_notes', {
      'id': note.id,
      'user_id': userId,
      'document_id': documentId,
      'page_number': note.pageNumber,
      'title': note.title,
      'content': note.content,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'PENDING',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueOutbox(userId, 'note', noteId, 'UPSERT', note.toSyncJson(), 0);
    return note;
  }

  Future<void> deleteDocumentNote(String userId, String noteId) async {
    final db = await _db;
    final existing = await db.query(
      'document_notes',
      columns: ['version', 'document_id'],
      where: 'id = ? AND user_id = ? AND deleted_at IS NULL',
      whereArgs: [noteId, userId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final prevVer = (existing.first['version'] as int?) ?? 1;
    final docId = existing.first['document_id'] as String?;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'document_notes',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': prevVer + 1,
        'sync_status': 'PENDING',
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: [noteId, userId],
    );
    await _enqueueOutbox(userId, 'note', noteId, 'DELETE', {
      'id': noteId,
      'documentId': docId,
      'deletedAt': now,
    }, prevVer);
  }

  // --- Reading Goals & Daily Activity ---
  Future<ReadingGoalModel> getReadingGoal(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'reading_goals',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final goal = ReadingGoalModel(
        id: _uuid.v4(),
        userId: userId,
        updatedAt: now,
      );
      await db.insert('reading_goals', {
        'id': goal.id,
        'user_id': userId,
        'daily_pages_target': goal.dailyPagesTarget,
        'daily_minutes_target': goal.dailyMinutesTarget,
        'weekly_docs_target': goal.weeklyDocsTarget,
        'reminder_enabled': 0,
        'reminder_hour': goal.reminderHour,
        'reminder_minute': goal.reminderMinute,
        'updated_at': now,
        'version': 1,
        'sync_status': 'PENDING',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return goal;
    }
    return _goalFromRow(rows.first);
  }

  Future<ReadingGoalModel> saveReadingGoal(
    String userId,
    ReadingGoalModel goal, {
    bool queueSync = true,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await db.query(
      'reading_goals',
      columns: ['id', 'version'],
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    final goalId = existing.isNotEmpty
        ? existing.first['id'] as String
        : (goal.id.isNotEmpty ? goal.id : _uuid.v4());
    final prevVer = existing.isNotEmpty
        ? ((existing.first['version'] as int?) ?? 1)
        : 0;
    final nextVer = prevVer + 1;
    final saved = ReadingGoalModel(
      id: goalId,
      userId: userId,
      dailyPagesTarget: goal.dailyPagesTarget.clamp(1, 1000),
      dailyMinutesTarget: goal.dailyMinutesTarget.clamp(1, 600),
      weeklyDocsTarget: goal.weeklyDocsTarget.clamp(1, 200),
      reminderEnabled: goal.reminderEnabled,
      reminderHour: goal.reminderHour.clamp(0, 23),
      reminderMinute: goal.reminderMinute.clamp(0, 59),
      updatedAt: now,
      version: nextVer,
    );
    await db.insert('reading_goals', {
      'id': saved.id,
      'user_id': userId,
      'daily_pages_target': saved.dailyPagesTarget,
      'daily_minutes_target': saved.dailyMinutesTarget,
      'weekly_docs_target': saved.weeklyDocsTarget,
      'reminder_enabled': saved.reminderEnabled ? 1 : 0,
      'reminder_hour': saved.reminderHour,
      'reminder_minute': saved.reminderMinute,
      'updated_at': now,
      'version': nextVer,
      'sync_status': queueSync ? 'PENDING' : 'SYNCED',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (queueSync) {
      await _enqueueOutbox(
        userId,
        'reading_goal',
        saved.id,
        'UPSERT',
        saved.toSyncJson(),
        prevVer,
      );
    }
    return saved;
  }

  Future<List<ReadingSessionModel>> listReadingSessions(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'reading_sessions',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'activity_date DESC',
    );
    return rows.map(_sessionFromRow).toList();
  }

  Future<void> recordReadingActivity(
    String userId, {
    String? documentId,
    int pagesDelta = 1,
    int secondsDelta = 30,
  }) async {
    final db = await _db;
    final now = DateTime.now();
    final dateStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final existing = await db.query(
      'reading_sessions',
      where: documentId == null
          ? 'user_id = ? AND activity_date = ? AND document_id IS NULL'
          : 'user_id = ? AND activity_date = ? AND document_id = ?',
      whereArgs: documentId == null
          ? [userId, dateStr]
          : [userId, dateStr, documentId],
      limit: 1,
    );
    final nowMs = now.millisecondsSinceEpoch;
    final String sessionId;
    final int totalPages;
    final int totalSeconds;
    if (existing.isEmpty) {
      sessionId = _uuid.v4();
      totalPages = pagesDelta < 0 ? 0 : pagesDelta;
      totalSeconds = secondsDelta < 0 ? 0 : secondsDelta;
      await db.insert('reading_sessions', {
        'id': sessionId,
        'user_id': userId,
        'document_id': documentId,
        'activity_date': dateStr,
        'pages_read': totalPages,
        'seconds_spent': totalSeconds,
        'updated_at': nowMs,
        'sync_status': 'PENDING',
      });
    } else {
      sessionId = existing.first['id'] as String;
      totalPages = ((existing.first['pages_read'] as int?) ?? 0) +
          (pagesDelta < 0 ? 0 : pagesDelta);
      totalSeconds = ((existing.first['seconds_spent'] as int?) ?? 0) +
          (secondsDelta < 0 ? 0 : secondsDelta);
      await db.update(
        'reading_sessions',
        {
          'pages_read': totalPages,
          'seconds_spent': totalSeconds,
          'updated_at': nowMs,
          'sync_status': 'PENDING',
        },
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    }
    final model = ReadingSessionModel(
      id: sessionId,
      userId: userId,
      documentId: documentId,
      activityDate: dateStr,
      pagesRead: totalPages,
      secondsSpent: totalSeconds,
      updatedAt: nowMs,
    );
    await _enqueueOutbox(
      userId,
      'reading_session',
      sessionId,
      'UPSERT',
      model.toSyncJson(),
      0,
    );
  }

  // --- Operation History ---
  Future<List<OperationHistoryModel>> listOperations(
    String userId, {
    int limit = 100,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'operation_history',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(_opFromRow).toList();
  }

  Future<void> recordOperation({
    required String userId,
    String? documentId,
    required String operationType,
    required String inputSummary,
    String? outputPath,
    int outputSize = 0,
    String status = 'SUCCESS',
    int durationMs = 0,
    String? detailsJson,
  }) async {
    final db = await _db;
    await db.insert('operation_history', {
      'id': _uuid.v4(),
      'user_id': userId,
      'document_id': documentId,
      'operation_type': operationType,
      'input_summary': inputSummary,
      'output_path': outputPath,
      'output_size': outputSize,
      'status': status,
      'duration_ms': durationMs,
      'details_json': detailsJson,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // --- Subscriptions (Free / Pro + Test Payment Flow + Data Preservation) ---
  Future<SubscriptionModel> getSubscription(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'subscriptions',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    if (rows.isEmpty) {
      final sub = SubscriptionModel(
        id: _uuid.v4(),
        userId: userId,
        plan: 'FREE',
        status: 'ACTIVE',
        startedAt: now,
        updatedAt: now,
      );
      await db.insert('subscriptions', {
        'id': sub.id,
        'user_id': userId,
        'plan': 'FREE',
        'status': 'ACTIVE',
        'started_at': now,
        'amount_cents': 0,
        'updated_at': now,
        'version': 1,
      });
      return sub;
    }
    final r = rows.first;
    final expiresAt = r['expires_at'] as int?;
    if ((r['plan'] as String) == 'PRO' &&
        expiresAt != null &&
        expiresAt < now) {
      return downgradeToFree(
        userId,
        reason: 'Pro subscription expired automatically',
      );
    }
    return SubscriptionModel(
      id: r['id'] as String,
      userId: userId,
      plan: r['plan'] as String,
      status: r['status'] as String,
      startedAt: r['started_at'] as int,
      expiresAt: expiresAt,
      paymentRef: r['payment_ref'] as String?,
      amountCents: (r['amount_cents'] as int?) ?? 0,
      updatedAt: r['updated_at'] as int,
    );
  }

  Future<SubscriptionModel> upgradeToPro(
    String userId, {
    required String paymentMethod,
    bool simulateFailure = false,
    int durationDays = 30,
  }) async {
    final db = await _db;
    final current = await getSubscription(userId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final ref = 'TESTPAY-${_uuid.v4().substring(0, 8).toUpperCase()}';

    if (simulateFailure || paymentMethod.toUpperCase().contains('FAIL')) {
      await db.insert('subscription_history', {
        'id': _uuid.v4(),
        'user_id': userId,
        'from_plan': current.plan,
        'to_plan': 'PRO',
        'status': 'PAYMENT_FAILED',
        'payment_ref': ref,
        'amount_cents': 999,
        'note': 'Simulated test payment failure ($paymentMethod)',
        'created_at': now,
      });
      throw Exception(
        'Test payment declined ($paymentMethod). Plan unchanged.',
      );
    }

    final expiresAt = DateTime.now()
        .add(Duration(days: durationDays))
        .millisecondsSinceEpoch;
    await db.update(
      'subscriptions',
      {
        'plan': 'PRO',
        'status': 'ACTIVE',
        'started_at': now,
        'expires_at': expiresAt,
        'payment_ref': ref,
        'amount_cents': 999,
        'updated_at': now,
        'version': 2,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    await db.update(
      'users',
      {'plan': 'PRO', 'updated_at': now},
      where: 'id = ?',
      whereArgs: [userId],
    );
    await db.insert('subscription_history', {
      'id': _uuid.v4(),
      'user_id': userId,
      'from_plan': current.plan,
      'to_plan': 'PRO',
      'status': 'SUCCEEDED',
      'payment_ref': ref,
      'amount_cents': 999,
      'note': 'Upgraded to Pro via $paymentMethod',
      'created_at': now,
    });
    return getSubscription(userId);
  }

  /// Downgrades plan to FREE while strictly preserving all documents, folders, bookmarks, notes, and annotations.
  Future<SubscriptionModel> downgradeToFree(
    String userId, {
    String reason = 'Downgraded to Free (all user data preserved)',
  }) async {
    final db = await _db;
    final current = await db.query(
      'subscriptions',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    final fromPlan = current.isNotEmpty
        ? (current.first['plan'] as String)
        : 'FREE';
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.update(
      'subscriptions',
      {
        'plan': 'FREE',
        'status': 'ACTIVE',
        'expires_at': null,
        'updated_at': now,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    await db.update(
      'users',
      {'plan': 'FREE', 'updated_at': now},
      where: 'id = ?',
      whereArgs: [userId],
    );
    await db.insert('subscription_history', {
      'id': _uuid.v4(),
      'user_id': userId,
      'from_plan': fromPlan,
      'to_plan': 'FREE',
      'status': 'DOWNGRADED',
      'amount_cents': 0,
      'note': reason,
      'created_at': now,
    });
    return getSubscription(userId);
  }

  Future<List<SubscriptionHistoryModel>> listSubscriptionHistory(
    String userId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'subscription_history',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows
        .map(
          (r) => SubscriptionHistoryModel(
            id: r['id'] as String,
            userId: userId,
            fromPlan: r['from_plan'] as String,
            toPlan: r['to_plan'] as String,
            status: r['status'] as String,
            paymentRef: r['payment_ref'] as String?,
            amountCents: (r['amount_cents'] as int?) ?? 0,
            note: r['note'] as String?,
            createdAt: r['created_at'] as int,
          ),
        )
        .toList();
  }

  // --- Pro Workspaces / Collaborations / Audit ---
  Future<List<WorkspaceModel>> listWorkspaces(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'workspaces',
      where: 'owner_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows
        .map(
          (r) => WorkspaceModel(
            id: r['id'] as String,
            ownerId: userId,
            name: r['name'] as String,
            description: r['description'] as String?,
            storageLimitMb: r['storage_limit_mb'] as int? ?? 10240,
            storageUsedBytes: r['storage_used_bytes'] as int? ?? 0,
            createdAt: r['created_at'] as int,
            updatedAt: r['updated_at'] as int,
          ),
        )
        .toList();
  }

  Future<void> createWorkspace(
    String userId,
    String name,
    String description,
  ) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('workspaces', {
      'id': _uuid.v4(),
      'owner_id': userId,
      'name': name.trim(),
      'description': description.trim(),
      'storage_limit_mb': 10240,
      'storage_used_bytes': 0,
      'created_at': now,
      'updated_at': now,
      'version': 1,
    });
  }

  Future<List<CollaborationModel>> listCollaborations(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'collaborations',
      where: 'owner_id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows
        .map(
          (r) => CollaborationModel(
            id: r['id'] as String,
            workspaceId: r['workspace_id'] as String?,
            documentId: r['document_id'] as String?,
            ownerId: userId,
            sharedWithUsername: r['shared_with_username'] as String,
            permission: r['permission'] as String,
            createdAt: r['created_at'] as int,
            updatedAt: r['updated_at'] as int,
          ),
        )
        .toList();
  }

  Future<void> addCollaboration(
    String userId, {
    String? documentId,
    String? workspaceId,
    required String username,
    required String permission,
  }) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('collaborations', {
      'id': _uuid.v4(),
      'workspace_id': workspaceId,
      'document_id': documentId,
      'owner_id': userId,
      'shared_with_username': username.trim(),
      'permission': permission.toUpperCase(),
      'created_at': now,
      'updated_at': now,
      'version': 1,
    });
  }

  Future<void> revokeCollaboration(String id) async {
    final db = await _db;
    await db.update(
      'collaborations',
      {'deleted_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> recordAudit(
    String userId,
    String actor,
    String action,
    String targetType,
    String? targetId,
    String details,
  ) async {
    final db = await _db;
    await db.insert('audit_logs', {
      'id': _uuid.v4(),
      'user_id': userId,
      'actor_username': actor,
      'action': action,
      'target_type': targetType,
      'target_id': targetId,
      'details': details,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Map<String, dynamic>>> listAuditLogs(String userId) async {
    final db = await _db;
    return db.query(
      'audit_logs',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: 100,
    );
  }

  // --- Sync Outbox & Remote Merge ---
  Future<void> _enqueueOutbox(
    String userId,
    String entityType,
    String entityId,
    String operation,
    Map<String, dynamic> payload,
    int baseVersion,
  ) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    // Preserve original base_version when coalescing pending outbox entries for the same entity
    final existing = await db.query(
      'sync_outbox',
      columns: ['base_version'],
      where: 'user_id = ? AND entity_type = ? AND entity_id = ?',
      whereArgs: [userId, entityType, entityId],
      limit: 1,
    );
    final preservedBaseVersion = existing.isNotEmpty
        ? ((existing.first['base_version'] as int?) ?? baseVersion)
        : baseVersion;
    await db.delete(
      'sync_outbox',
      where: 'user_id = ? AND entity_type = ? AND entity_id = ?',
      whereArgs: [userId, entityType, entityId],
    );
    await db.insert('sync_outbox', {
      'id': _uuid.v4(),
      'user_id': userId,
      'entity_type': entityType,
      'entity_id': entityId,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'base_version': preservedBaseVersion,
      'retry_count': 0,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<List<Map<String, dynamic>>> pendingOutbox(String userId) async {
    final db = await _db;
    return db.query(
      'sync_outbox',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
  }

  Future<int> pendingOutboxCount(String userId) async {
    final db = await _db;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM sync_outbox WHERE user_id = ?',
            [userId],
          ),
        ) ??
        0;
  }

  Future<void> clearOutboxIds(List<String> entityIds, {String? userId}) async {
    if (entityIds.isEmpty) return;
    final db = await _db;
    final placeholders = List.filled(entityIds.length, '?').join(',');
    if (userId != null) {
      await db.delete(
        'sync_outbox',
        where: 'user_id = ? AND entity_id IN ($placeholders)',
        whereArgs: [userId, ...entityIds],
      );
    } else {
      await db.delete(
        'sync_outbox',
        where: 'entity_id IN ($placeholders)',
        whereArgs: entityIds,
      );
    }
  }

  Future<void> markOutboxRetryError(String outboxId, String error) async {
    final db = await _db;
    await db.rawUpdate(
      'UPDATE sync_outbox SET retry_count = retry_count + 1, last_error = ?, updated_at = ? WHERE id = ?',
      [error, DateTime.now().millisecondsSinceEpoch, outboxId],
    );
  }

  Future<void> applyRemotePull(
    String userId,
    Map<String, dynamic> pullData,
  ) async {
    final db = await _db;
    final pendingRows = await db.query(
      'sync_outbox',
      columns: ['entity_type', 'entity_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    final pendingKeys = pendingRows
        .map((r) => '${r['entity_type']}:${r['entity_id']}')
        .toSet();

    final folders = (pullData['folders'] as List<dynamic>?) ?? const [];
    for (final raw in folders) {
      final f = raw as Map<String, dynamic>;
      if (pendingKeys.contains('folder:${f['id']}')) continue;
      await db.insert('folders', {
        'id': f['id'],
        'user_id': userId,
        'parent_id': f['parentId'],
        'name': f['name'],
        'color': f['color'] ?? 0xFF2563EB,
        'created_at': f['createdAt'],
        'updated_at': f['updatedAt'],
        'deleted_at': f['deletedAt'],
        'version': f['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final tags = (pullData['tags'] as List<dynamic>?) ?? const [];
    for (final raw in tags) {
      final t = raw as Map<String, dynamic>;
      if (pendingKeys.contains('tag:${t['id']}')) continue;
      await db.insert('tags', {
        'id': t['id'],
        'user_id': userId,
        'name': t['name'],
        'category': t['category'] ?? 'General',
        'color': t['color'] ?? 0xFF2563EB,
        'created_at': t['createdAt'],
        'updated_at': t['updatedAt'],
        'deleted_at': t['deletedAt'],
        'version': t['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final docs = (pullData['documents'] as List<dynamic>?) ?? const [];
    for (final raw in docs) {
      final d = raw as Map<String, dynamic>;
      if (pendingKeys.contains('document:${d['id']}')) continue;
      final existing = await db.query(
        'documents',
        columns: ['local_path'],
        where: 'id = ?',
        whereArgs: [d['id']],
        limit: 1,
      );
      final localPath = existing.isNotEmpty
          ? existing.first['local_path'] as String?
          : null;
      await db.insert('documents', {
        'id': d['id'],
        'user_id': userId,
        'folder_id': d['folderId'],
        'title': d['title'],
        'file_name': d['fileName'],
        'local_path': localPath,
        'storage_key': d['storageKey'] ?? '${d['id']}.pdf',
        'file_size': d['fileSize'] ?? 0,
        'page_count': d['pageCount'] ?? 1,
        'checksum': d['checksum'],
        'is_favorite': d['favorite'] == true ? 1 : 0,
        'is_pinned': d['pinned'] == true ? 1 : 0,
        'last_page': d['lastPage'] ?? 1,
        'reading_progress': d['readingProgress'] ?? 0.0,
        'last_opened_at': d['lastOpenedAt'],
        'is_encrypted': d['encrypted'] == true ? 1 : 0,
        'has_password': d['hasPassword'] == true ? 1 : 0,
        'password_hint': d['passwordHint'],
        'permissions_json': d['permissionsJson'],
        'cloud_backed_up': d['cloudBackedUp'] == true ? 1 : 0,
        'cloud_object_key': d['cloudObjectKey'],
        'created_at': d['createdAt'],
        'updated_at': d['updatedAt'],
        'deleted_at': d['deletedAt'],
        'version': d['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final tagIds = (d['tagIds'] as List<dynamic>?) ?? const [];
      await db.delete(
        'document_tags',
        where: 'document_id = ?',
        whereArgs: [d['id']],
      );
      for (final tid in tagIds) {
        await db.insert('document_tags', {
          'document_id': d['id'],
          'tag_id': tid,
          'created_at': d['updatedAt'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }

    final bookmarks = (pullData['bookmarks'] as List<dynamic>?) ?? const [];
    for (final raw in bookmarks) {
      final b = raw as Map<String, dynamic>;
      if (pendingKeys.contains('bookmark:${b['id']}')) continue;
      await db.insert('bookmarks', {
        'id': b['id'],
        'user_id': userId,
        'document_id': b['documentId'],
        'page_number': b['pageNumber'],
        'title': b['title'],
        'note': b['note'],
        'created_at': b['createdAt'],
        'updated_at': b['updatedAt'],
        'deleted_at': b['deletedAt'],
        'version': b['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final annotations = (pullData['annotations'] as List<dynamic>?) ?? const [];
    for (final raw in annotations) {
      final a = raw as Map<String, dynamic>;
      if (pendingKeys.contains('annotation:${a['id']}')) continue;
      await db.insert('annotations', {
        'id': a['id'],
        'user_id': userId,
        'document_id': a['documentId'],
        'page_number': a['pageNumber'],
        'type': a['type'],
        'color': a['color'],
        'stroke_width': a['strokeWidth'] ?? 2.5,
        'bounds_json': a['boundsJson'],
        'points_json': a['pointsJson'],
        'content': a['content'],
        'author': a['author'],
        'created_at': a['createdAt'],
        'updated_at': a['updatedAt'],
        'deleted_at': a['deletedAt'],
        'version': a['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final notes = (pullData['notes'] as List<dynamic>?) ?? const [];
    for (final raw in notes) {
      final n = raw as Map<String, dynamic>;
      if (pendingKeys.contains('note:${n['id']}')) continue;
      await db.insert('document_notes', {
        'id': n['id'],
        'user_id': userId,
        'document_id': n['documentId'],
        'page_number': n['pageNumber'] ?? 1,
        'title': n['title'],
        'content': n['content'],
        'created_at': n['createdAt'],
        'updated_at': n['updatedAt'],
        'deleted_at': n['deletedAt'],
        'version': n['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final rawGoal = pullData['readingGoal'];
    if (rawGoal is Map<String, dynamic> &&
        !pendingKeys.contains('reading_goal:${rawGoal['id']}')) {
      await db.insert('reading_goals', {
        'id': rawGoal['id'],
        'user_id': userId,
        'daily_pages_target': rawGoal['dailyPagesTarget'] ?? 20,
        'daily_minutes_target': rawGoal['dailyMinutesTarget'] ?? 30,
        'weekly_docs_target': rawGoal['weeklyDocsTarget'] ?? 3,
        'reminder_enabled': rawGoal['reminderEnabled'] == true ? 1 : 0,
        'reminder_hour': rawGoal['reminderHour'] ?? 20,
        'reminder_minute': rawGoal['reminderMinute'] ?? 0,
        'updated_at': rawGoal['updatedAt'],
        'version': rawGoal['version'] ?? 1,
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final sessions = (pullData['readingSessions'] as List<dynamic>?) ?? const [];
    for (final raw in sessions) {
      final s = raw as Map<String, dynamic>;
      if (pendingKeys.contains('reading_session:${s['id']}')) continue;
      await db.insert('reading_sessions', {
        'id': s['id'],
        'user_id': userId,
        'document_id': s['documentId'],
        'activity_date': s['activityDate'],
        'pages_read': s['pagesRead'] ?? 0,
        'seconds_spent': s['secondsSpent'] ?? 0,
        'updated_at': s['updatedAt'],
        'sync_status': 'SYNCED',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  FolderModel _folderFromRow(Map<String, dynamic> r) => FolderModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    parentId: r['parent_id'] as String?,
    name: r['name'] as String,
    color: (r['color'] as int?) ?? 0xFF2563EB,
    createdAt: r['created_at'] as int,
    updatedAt: r['updated_at'] as int,
    deletedAt: r['deleted_at'] as int?,
    version: (r['version'] as int?) ?? 1,
    syncStatus: (r['sync_status'] as String?) ?? 'PENDING',
  );

  DocumentModel _docFromRow(Map<String, dynamic> r, List<String> tagIds) =>
      DocumentModel(
        id: r['id'] as String,
        userId: r['user_id'] as String,
        folderId: r['folder_id'] as String?,
        title: r['title'] as String,
        fileName: r['file_name'] as String,
        localPath: r['local_path'] as String?,
        storageKey: r['storage_key'] as String,
        fileSize: (r['file_size'] as int?) ?? 0,
        pageCount: (r['page_count'] as int?) ?? 1,
        checksum: r['checksum'] as String?,
        isFavorite: (r['is_favorite'] as int? ?? 0) == 1,
        isPinned: (r['is_pinned'] as int? ?? 0) == 1,
        lastPage: (r['last_page'] as int?) ?? 1,
        readingProgress: (r['reading_progress'] as num?)?.toDouble() ?? 0.0,
        lastOpenedAt: r['last_opened_at'] as int?,
        isEncrypted: (r['is_encrypted'] as int? ?? 0) == 1,
        hasPassword: (r['has_password'] as int? ?? 0) == 1,
        passwordHint: r['password_hint'] as String?,
        permissionsJson: r['permissions_json'] as String?,
        cloudBackedUp: (r['cloud_backed_up'] as int? ?? 0) == 1,
        cloudObjectKey: r['cloud_object_key'] as String?,
        tagIds: tagIds,
        createdAt: r['created_at'] as int,
        updatedAt: r['updated_at'] as int,
        deletedAt: r['deleted_at'] as int?,
        version: (r['version'] as int?) ?? 1,
        syncStatus: (r['sync_status'] as String?) ?? 'PENDING',
      );

  TagModel _tagFromRow(Map<String, dynamic> r) => TagModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    name: r['name'] as String,
    category: (r['category'] as String?) ?? 'General',
    color: (r['color'] as int?) ?? 0xFF2563EB,
    createdAt: r['created_at'] as int,
    updatedAt: r['updated_at'] as int,
    deletedAt: r['deleted_at'] as int?,
    version: (r['version'] as int?) ?? 1,
  );

  BookmarkModel _bookmarkFromRow(Map<String, dynamic> r) => BookmarkModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    documentId: r['document_id'] as String,
    pageNumber: r['page_number'] as int,
    title: r['title'] as String,
    note: r['note'] as String?,
    createdAt: r['created_at'] as int,
    updatedAt: r['updated_at'] as int,
    deletedAt: r['deleted_at'] as int?,
    version: (r['version'] as int?) ?? 1,
  );

  AnnotationModel _annotationFromRow(Map<String, dynamic> r) => AnnotationModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    documentId: r['document_id'] as String,
    pageNumber: r['page_number'] as int,
    type: r['type'] as String,
    color: (r['color'] as int?) ?? 0xFFFDE047,
    strokeWidth: (r['stroke_width'] as num?)?.toDouble() ?? 2.5,
    boundsJson: r['bounds_json'] as String?,
    pointsJson: r['points_json'] as String?,
    content: r['content'] as String?,
    author: r['author'] as String?,
    createdAt: r['created_at'] as int,
    updatedAt: r['updated_at'] as int,
    deletedAt: r['deleted_at'] as int?,
    version: (r['version'] as int?) ?? 1,
  );

  NoteModel _noteFromRow(Map<String, dynamic> r) => NoteModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    title: r['title'] as String,
    content: r['content'] as String,
    createdAt: r['created_at'] as int,
    updatedAt: r['updated_at'] as int,
  );

  DocumentNoteModel _docNoteFromRow(Map<String, dynamic> r) => DocumentNoteModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    documentId: r['document_id'] as String,
    pageNumber: (r['page_number'] as int?) ?? 1,
    title: r['title'] as String,
    content: r['content'] as String,
    createdAt: r['created_at'] as int,
    updatedAt: r['updated_at'] as int,
    deletedAt: r['deleted_at'] as int?,
    version: (r['version'] as int?) ?? 1,
  );

  ReadingGoalModel _goalFromRow(Map<String, dynamic> r) => ReadingGoalModel(
    id: r['id'] as String,
    userId: r['user_id'] as String,
    dailyPagesTarget: (r['daily_pages_target'] as int?) ?? 20,
    dailyMinutesTarget: (r['daily_minutes_target'] as int?) ?? 30,
    weeklyDocsTarget: (r['weekly_docs_target'] as int?) ?? 3,
    reminderEnabled: (r['reminder_enabled'] as int? ?? 0) == 1,
    reminderHour: (r['reminder_hour'] as int?) ?? 20,
    reminderMinute: (r['reminder_minute'] as int?) ?? 0,
    updatedAt: r['updated_at'] as int,
    version: (r['version'] as int?) ?? 1,
  );

  ReadingSessionModel _sessionFromRow(Map<String, dynamic> r) =>
      ReadingSessionModel(
        id: r['id'] as String,
        userId: r['user_id'] as String,
        documentId: r['document_id'] as String?,
        activityDate: r['activity_date'] as String,
        pagesRead: (r['pages_read'] as int?) ?? 0,
        secondsSpent: (r['seconds_spent'] as int?) ?? 0,
        updatedAt: r['updated_at'] as int,
      );

  OperationHistoryModel _opFromRow(Map<String, dynamic> r) =>
      OperationHistoryModel(
        id: r['id'] as String,
        userId: r['user_id'] as String,
        documentId: r['document_id'] as String?,
        operationType: r['operation_type'] as String,
        inputSummary: r['input_summary'] as String,
        outputPath: r['output_path'] as String?,
        outputSize: (r['output_size'] as int?) ?? 0,
        status: r['status'] as String,
        durationMs: (r['duration_ms'] as int?) ?? 0,
        detailsJson: r['details_json'] as String?,
        createdAt: r['created_at'] as int,
      );
}
