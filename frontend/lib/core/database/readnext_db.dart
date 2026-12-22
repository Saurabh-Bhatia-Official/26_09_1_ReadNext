import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/app_models.dart';
import '../local_storage/file_storage.dart';

class ReadNextDatabase {
  ReadNextDatabase._();

  static final ReadNextDatabase instance = ReadNextDatabase._();
  static const _uuid = Uuid();
  static bool _factoryInitialized = false;

  Database? _db;
  Future<Database>? _openFuture;

  Future<Database> get database {
    if (_db != null && _db!.isOpen) return Future.value(_db!);
    return _openFuture ??= _openInternal();
  }

  Future<Database> _openInternal() async {
    try {
      await _ensureFactory();
      await LocalFileStorage.ensureInitialized();

      String dbPath;
      if (kIsWeb) {
        dbPath = 'readnext.db';
      } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final dir = await _supportDir();
        dbPath = p.join(dir.path, 'readnext.db');
      } else {
        final dir = await getDatabasesPath();
        dbPath = p.join(dir, 'readnext.db');
      }

      _db = await openDatabase(
        dbPath,
        version: 4,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _migrateV1ToV2(db);
          }
          if (oldVersion < 3) {
            await _migrateV2ToV3(db);
          }
          if (oldVersion < 4) {
            await _migrateV3ToV4(db);
          }
        },
      );
      await _purgeExpiredTrash();
      return _db!;
    } finally {
      _openFuture = null;
    }
  }

  /// Opens an isolated in-memory database for automated unit/widget tests.
  Future<void> openForTest(Database testDb) async {
    _db = testDb;
  }

  static Future<void> _ensureFactory() async {
    if (_factoryInitialized) return;
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _factoryInitialized = true;
  }

  static Future<Directory> _supportDir() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id TEXT PRIMARY KEY,
        username TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        display_name TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'USER',
        plan TEXT NOT NULL DEFAULT 'FREE',
        is_demo INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS folders (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        parent_id TEXT,
        name TEXT NOT NULL,
        color INTEGER NOT NULL DEFAULT 4280391411,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        folder_id TEXT,
        title TEXT NOT NULL,
        file_name TEXT NOT NULL,
        local_path TEXT,
        storage_key TEXT NOT NULL,
        file_size INTEGER NOT NULL DEFAULT 0,
        page_count INTEGER NOT NULL DEFAULT 1,
        checksum TEXT,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        last_page INTEGER NOT NULL DEFAULT 1,
        reading_progress REAL NOT NULL DEFAULT 0.0,
        last_opened_at INTEGER,
        is_encrypted INTEGER NOT NULL DEFAULT 0,
        has_password INTEGER NOT NULL DEFAULT 0,
        password_hint TEXT,
        permissions_json TEXT,
        cloud_backed_up INTEGER NOT NULL DEFAULT 0,
        cloud_object_key TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tags (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'General',
        color INTEGER NOT NULL DEFAULT 4280391411,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS document_tags (
        document_id TEXT NOT NULL,
        tag_id TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        PRIMARY KEY (document_id, tag_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookmarks (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        document_id TEXT NOT NULL,
        page_number INTEGER NOT NULL,
        title TEXT NOT NULL,
        note TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS annotations (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        document_id TEXT NOT NULL,
        page_number INTEGER NOT NULL,
        type TEXT NOT NULL,
        color INTEGER NOT NULL DEFAULT 4294961979,
        stroke_width REAL NOT NULL DEFAULT 2.5,
        bounds_json TEXT,
        points_json TEXT,
        content TEXT,
        author TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS annotation_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        document_id TEXT NOT NULL,
        before_json TEXT,
        after_json TEXT,
        is_undone INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS document_text_index (
        document_id TEXT PRIMARY KEY,
        extracted_text TEXT NOT NULL,
        ocr_language TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS operation_history (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        document_id TEXT,
        operation_type TEXT NOT NULL,
        input_summary TEXT NOT NULL,
        output_path TEXT,
        output_size INTEGER DEFAULT 0,
        status TEXT NOT NULL,
        duration_ms INTEGER NOT NULL DEFAULT 0,
        details_json TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscriptions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL UNIQUE,
        plan TEXT NOT NULL DEFAULT 'FREE',
        status TEXT NOT NULL DEFAULT 'ACTIVE',
        started_at INTEGER NOT NULL,
        expires_at INTEGER,
        payment_ref TEXT,
        amount_cents INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        version INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscription_history (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        from_plan TEXT NOT NULL,
        to_plan TEXT NOT NULL,
        status TEXT NOT NULL,
        payment_ref TEXT,
        amount_cents INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workspaces (
        id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        storage_limit_mb INTEGER NOT NULL DEFAULT 1024,
        storage_used_bytes INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS collaborations (
        id TEXT PRIMARY KEY,
        workspace_id TEXT,
        document_id TEXT,
        owner_id TEXT NOT NULL,
        shared_with_username TEXT NOT NULL,
        permission TEXT NOT NULL DEFAULT 'VIEW',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        actor_username TEXT NOT NULL,
        action TEXT NOT NULL,
        target_type TEXT NOT NULL,
        target_id TEXT,
        details TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        base_version INTEGER NOT NULL DEFAULT 0,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE TABLE IF NOT EXISTS sync_state (k TEXT PRIMARY KEY, v TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS app_settings (k TEXT PRIMARY KEY, v TEXT NOT NULL)',
    );

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_folders_user ON folders(user_id, deleted_at, updated_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_docs_user_folder ON documents(user_id, folder_id, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_docs_favorite ON documents(user_id, is_favorite, is_pinned, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_docs_recent ON documents(user_id, last_opened_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tags_user ON tags(user_id, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bookmarks_doc ON bookmarks(document_id, deleted_at, page_number)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_annotations_doc ON annotations(document_id, page_number, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_annotation_history_doc ON annotation_history(user_id, document_id, id DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_user_updated ON notes(user_id, deleted_at, updated_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ops_user ON operation_history(user_id, created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_outbox_user ON sync_outbox(user_id, created_at ASC)',
    );
    await _migrateV3ToV4(db);
  }

  static Future<void> _migrateV1ToV2(Database db) async {
    for (final sql in [
      "ALTER TABLE workspaces ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'PENDING'",
      "ALTER TABLE collaborations ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'PENDING'",
    ]) {
      try {
        await db.execute(sql);
      } catch (_) {}
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_folders_user ON folders(user_id, deleted_at, updated_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_docs_favorite ON documents(user_id, is_favorite, is_pinned, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tags_user ON tags(user_id, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ops_user ON operation_history(user_id, created_at DESC)',
    );
  }

  static Future<void> _migrateV2ToV3(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS annotation_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        document_id TEXT NOT NULL,
        before_json TEXT,
        after_json TEXT,
        is_undone INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_annotation_history_doc ON annotation_history(user_id, document_id, id DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_user_updated ON notes(user_id, deleted_at, updated_at DESC)',
    );
  }

  static Future<void> _migrateV3ToV4(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS document_notes (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        document_id TEXT NOT NULL,
        page_number INTEGER NOT NULL DEFAULT 1,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reading_goals (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL UNIQUE,
        daily_pages_target INTEGER NOT NULL DEFAULT 20,
        daily_minutes_target INTEGER NOT NULL DEFAULT 30,
        weekly_docs_target INTEGER NOT NULL DEFAULT 3,
        reminder_enabled INTEGER NOT NULL DEFAULT 0,
        reminder_hour INTEGER NOT NULL DEFAULT 20,
        reminder_minute INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reading_sessions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        document_id TEXT,
        activity_date TEXT NOT NULL,
        pages_read INTEGER NOT NULL DEFAULT 0,
        seconds_spent INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'PENDING'
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_doc_notes_doc ON document_notes(document_id, deleted_at, updated_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_reading_sessions_user_date ON reading_sessions(user_id, activity_date)',
    );
  }

  static Future<void> createSchemaForTest(Database db) => _createSchema(db);

  Future<void> _purgeExpiredTrash() async {
    final db = _db;
    if (db == null) return;
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    final expired = await db.query(
      'documents',
      columns: ['id', 'storage_key', 'local_path'],
      where: 'deleted_at IS NOT NULL AND deleted_at < ?',
      whereArgs: [cutoff],
    );
    for (final row in expired) {
      await LocalFileStorage.deleteBytes(
        (row['storage_key'] as String?) ?? '',
        localPath: row['local_path'] as String?,
      );
    }
    await db.delete(
      'documents',
      where: 'deleted_at IS NOT NULL AND deleted_at < ?',
      whereArgs: [cutoff],
    );
  }

  // Salted SHA-256 password hashing for offline local auth
  static String hashPassword(String password) {
    final rng = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final salt = base64Url.encode(saltBytes);
    final digest = sha256.convert(utf8.encode('$salt:$password')).toString();
    return '$salt\$$digest';
  }

  static bool verifyPassword(String password, String storedHash) {
    final parts = storedHash.split('\$');
    if (parts.length != 2) return false;
    final digest = sha256
        .convert(utf8.encode('${parts[0]}:$password'))
        .toString();
    return digest == parts[1];
  }

  // Auth / User operations
  Future<AppUserModel> registerLocalUser({
    required String username,
    required String password,
    String? idOverride,
    String plan = 'FREE',
    String role = 'USER',
  }) async {
    final db = await database;
    final clean = username.trim();
    final existing = await db.query(
      'users',
      where: 'LOWER(username) = LOWER(?) AND deleted_at IS NULL',
      whereArgs: [clean],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw Exception('Username "$clean" already exists');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = idOverride ?? _uuid.v4();
    await db.insert('users', {
      'id': id,
      'username': clean,
      'password_hash': hashPassword(password),
      'display_name': clean,
      'role': role,
      'plan': plan,
      'is_demo': 0,
      'created_at': now,
      'updated_at': now,
      'version': 1,
    });
    await db.insert('subscriptions', {
      'id': _uuid.v4(),
      'user_id': id,
      'plan': plan,
      'status': 'ACTIVE',
      'started_at': now,
      'amount_cents': 0,
      'updated_at': now,
      'version': 1,
    });
    return AppUserModel(
      id: id,
      username: clean,
      displayName: clean,
      role: role,
      plan: plan,
      isDemo: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<AppUserModel?> authenticateLocalUser(
    String username,
    String password,
  ) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'LOWER(username) = LOWER(?) AND deleted_at IS NULL',
      whereArgs: [username.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final storedHash = row['password_hash'] as String;
    if (!verifyPassword(password, storedHash)) return null;
    return _userFromRow(row);
  }

  Future<void> upsertSyncedUser(
    AppUserModel user, {
    String? passwordForLocalCache,
  }) async {
    final db = await database;
    final existingById = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    final existingByName = existingById.isEmpty
        ? await db.query(
            'users',
            where: 'LOWER(username) = LOWER(?)',
            whereArgs: [user.username],
            limit: 1,
          )
        : const <Map<String, Object?>>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    if (existingById.isEmpty && existingByName.isEmpty) {
      await db.insert('users', {
        'id': user.id,
        'username': user.username,
        'password_hash': passwordForLocalCache != null
            ? hashPassword(passwordForLocalCache)
            : hashPassword(_uuid.v4()),
        'display_name': user.displayName,
        'role': user.role,
        'plan': user.plan,
        'is_demo': user.isDemo ? 1 : 0,
        'created_at': user.createdAt,
        'updated_at': user.updatedAt,
        'version': user.version,
      });
      await db.insert('subscriptions', {
        'id': _uuid.v4(),
        'user_id': user.id,
        'plan': user.plan,
        'status': 'ACTIVE',
        'started_at': now,
        'amount_cents': 0,
        'updated_at': now,
        'version': 1,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else if (existingByName.isNotEmpty) {
      final oldId = existingByName.first['id'] as String;
      await db.transaction((txn) async {
        await txn.insert('users', {
          'id': user.id,
          'username': '${user.username}__migrating_${user.id}',
          'password_hash': passwordForLocalCache != null
              ? hashPassword(passwordForLocalCache)
              : (existingByName.first['password_hash'] as String),
          'display_name': user.displayName,
          'role': user.role,
          'plan': user.plan,
          'is_demo': user.isDemo ? 1 : 0,
          'created_at': user.createdAt,
          'updated_at': user.updatedAt,
          'version': user.version,
        });
        for (final tbl in [
          'folders',
          'documents',
          'tags',
          'bookmarks',
          'annotations',
          'operation_history',
          'subscriptions',
          'subscription_history',
          'audit_logs',
          'sync_outbox',
        ]) {
          await txn.update(
            tbl,
            {'user_id': user.id},
            where: 'user_id = ?',
            whereArgs: [oldId],
          );
        }
        for (final tbl in ['workspaces', 'collaborations']) {
          await txn.update(
            tbl,
            {'owner_id': user.id},
            where: 'owner_id = ?',
            whereArgs: [oldId],
          );
        }
        await txn.delete('users', where: 'id = ?', whereArgs: [oldId]);
        await txn.update(
          'users',
          {'username': user.username},
          where: 'id = ?',
          whereArgs: [user.id],
        );
      });
    } else {
      await db.update(
        'users',
        {
          'display_name': user.displayName,
          'role': user.role,
          'plan': user.plan,
          'updated_at': user.updatedAt,
          'version': user.version,
          if (passwordForLocalCache != null)
            'password_hash': hashPassword(passwordForLocalCache),
        },
        where: 'id = ?',
        whereArgs: [user.id],
      );
    }
  }

  Future<AppUserModel> getOrCreateDemoUser() async {
    final db = await database;
    final existing = await db.query(
      'users',
      where: 'is_demo = 1 AND deleted_at IS NULL',
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final user = _userFromRow(existing.first);
      await _ensureDemoSeedData(user.id);
      return user;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final demoId = 'demo-user-readnext';
    await db.insert('users', {
      'id': demoId,
      'username': 'demo_reader',
      'password_hash': hashPassword('demo_offline'),
      'display_name': 'Demo Reader',
      'role': 'USER',
      'plan': 'FREE',
      'is_demo': 1,
      'created_at': now,
      'updated_at': now,
      'version': 1,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.insert('subscriptions', {
      'id': 'sub-demo',
      'user_id': demoId,
      'plan': 'FREE',
      'status': 'ACTIVE',
      'started_at': now,
      'amount_cents': 0,
      'updated_at': now,
      'version': 1,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _ensureDemoSeedData(demoId);
    return AppUserModel(
      id: demoId,
      username: 'demo_reader',
      displayName: 'Demo Reader',
      role: 'USER',
      plan: 'FREE',
      isDemo: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> _ensureDemoSeedData(String userId) async {
    final db = await database;
    final docCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM documents WHERE user_id = ?',
            [userId],
          ),
        ) ??
        0;
    if (docCount > 0) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final workFolderId = _uuid.v4();
    final studyFolderId = _uuid.v4();
    await db.insert('folders', {
      'id': workFolderId,
      'user_id': userId,
      'name': 'Work & Contracts',
      'color': 0xFF2563EB,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'SYNCED',
    });
    await db.insert('folders', {
      'id': studyFolderId,
      'user_id': userId,
      'name': 'Study & Guides',
      'color': 0xFF059669,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'SYNCED',
    });

    final tagId1 = _uuid.v4();
    final tagId2 = _uuid.v4();
    await db.insert('tags', {
      'id': tagId1,
      'user_id': userId,
      'name': 'Important',
      'category': 'Priority',
      'color': 0xFFDC2626,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'SYNCED',
    });
    await db.insert('tags', {
      'id': tagId2,
      'user_id': userId,
      'name': 'Guide',
      'category': 'Reference',
      'color': 0xFF7C3AED,
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'SYNCED',
    });

    final sample1 = await _generateSamplePdf(
      title: 'ReadNext Quick Start Guide',
      sections: [
        'Welcome to ReadNext - your offline-first PDF reading and productivity suite.',
        'Chapter 1: Reading Modes\nSwitch seamlessly between Single Page, Continuous Scroll, Book View, and Fullscreen Night Mode.',
        'Chapter 2: Annotations & Organization\nAdd bookmarks, highlights, notes, freehand drawings, shapes, and stamps - all stored in local SQLite.',
        'Chapter 3: PDF Utility Suite\nMerge, split, compress, rotate, extract pages, watermark, number pages, and protect PDFs locally offline.',
      ],
    );
    final sample2 = await _generateSamplePdf(
      title: 'Q4 Architecture & Sync Overview',
      sections: [
        'ReadNext Sync Architecture\nLocal SQLite serves every view immediately without blocking on remote PostgreSQL.',
        'Conflict Resolution & Tombstones\nEach record carries a UUID, version number, updated_at timestamp, and deleted_at tombstone for reliable eventual consistency.',
      ],
    );

    final doc1Id = _uuid.v4();
    final doc2Id = _uuid.v4();
    final key1 = 'demo_$doc1Id.pdf';
    final key2 = 'demo_$doc2Id.pdf';
    final path1 = await LocalFileStorage.saveBytes(key1, sample1);
    final path2 = await LocalFileStorage.saveBytes(key2, sample2);

    await db.insert('documents', {
      'id': doc1Id,
      'user_id': userId,
      'folder_id': studyFolderId,
      'title': 'ReadNext Quick Start Guide',
      'file_name': 'ReadNext_Quick_Start.pdf',
      'local_path': path1,
      'storage_key': key1,
      'file_size': sample1.length,
      'page_count': 4,
      'checksum': sha256.convert(sample1).toString(),
      'is_favorite': 1,
      'is_pinned': 1,
      'last_page': 1,
      'reading_progress': 0.25,
      'last_opened_at': now - 120000,
      'created_at': now - 300000,
      'updated_at': now - 120000,
      'version': 1,
      'sync_status': 'SYNCED',
    });
    await db.insert('documents', {
      'id': doc2Id,
      'user_id': userId,
      'folder_id': workFolderId,
      'title': 'Q4 Architecture & Sync Overview',
      'file_name': 'Architecture_Sync_Overview.pdf',
      'local_path': path2,
      'storage_key': key2,
      'file_size': sample2.length,
      'page_count': 2,
      'checksum': sha256.convert(sample2).toString(),
      'is_favorite': 1,
      'is_pinned': 0,
      'last_page': 1,
      'reading_progress': 0.5,
      'last_opened_at': now - 60000,
      'created_at': now - 250000,
      'updated_at': now - 60000,
      'version': 1,
      'sync_status': 'SYNCED',
    });

    await db.insert('document_tags', {
      'document_id': doc1Id,
      'tag_id': tagId2,
      'created_at': now,
    });
    await db.insert('document_tags', {
      'document_id': doc2Id,
      'tag_id': tagId1,
      'created_at': now,
    });

    await db.insert('document_text_index', {
      'document_id': doc1Id,
      'extracted_text':
          'Welcome to ReadNext offline-first PDF reading modes annotations bookmarks highlights SQLite merge split watermark',
      'ocr_language': 'eng',
      'updated_at': now,
    });
    await db.insert('document_text_index', {
      'document_id': doc2Id,
      'extracted_text':
          'ReadNext Sync Architecture SQLite PostgreSQL conflict resolution tombstones eventual consistency',
      'ocr_language': 'eng',
      'updated_at': now,
    });

    await db.insert('bookmarks', {
      'id': _uuid.v4(),
      'user_id': userId,
      'document_id': doc1Id,
      'page_number': 2,
      'title': 'Annotations & Organization',
      'note': 'Key overview of local SQLite annotations',
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'SYNCED',
    });

    await db.insert('annotations', {
      'id': _uuid.v4(),
      'user_id': userId,
      'document_id': doc1Id,
      'page_number': 0,
      'type': 'note',
      'color': 0xFFF59E0B,
      'stroke_width': 2.0,
      'bounds_json': jsonEncode({'x': 0.12, 'y': 0.25, 'w': 0.4, 'h': 0.08}),
      'content': 'Sample persisted note in Demo Mode — works 100% offline!',
      'author': 'Demo Reader',
      'created_at': now,
      'updated_at': now,
      'version': 1,
      'sync_status': 'SYNCED',
    });

    await db.insert('operation_history', {
      'id': _uuid.v4(),
      'user_id': userId,
      'document_id': doc1Id,
      'operation_type': 'IMPORT',
      'input_summary': 'Seeded ReadNext_Quick_Start.pdf (4 pages)',
      'output_path': path1,
      'output_size': sample1.length,
      'status': 'SUCCESS',
      'duration_ms': 42,
      'created_at': now,
    });
  }

  static Future<Uint8List> _generateSamplePdf({
    required String title,
    required List<String> sections,
  }) async {
    final doc = pw.Document(title: title, author: 'ReadNext');
    for (int i = 0; i < sections.length; i++) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Padding(
            padding: const pw.EdgeInsets.all(36),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Divider(color: PdfColors.blue200),
                pw.SizedBox(height: 16),
                pw.Text(
                  'Section ${i + 1}',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  sections[i],
                  style: const pw.TextStyle(fontSize: 13, lineSpacing: 5),
                ),
                pw.Spacer(),
                pw.Text(
                  'Page ${i + 1} of ${sections.length} | ReadNext Offline Sample',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return doc.save();
  }

  Future<AppUserModel?> getUserById(String userId) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _userFromRow(rows.first);
  }

  Future<void> updateUserProfile(String userId, String displayName) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'users',
      {'display_name': displayName.trim(), 'updated_at': now},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<bool> changeLocalPassword(
    String userId,
    String currentPassword,
    String newPassword,
  ) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final currentHash = rows.first['password_hash'] as String;
    if (!verifyPassword(currentPassword, currentHash)) return false;
    await db.update(
      'users',
      {
        'password_hash': hashPassword(newPassword),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
    return true;
  }

  // Settings key/value
  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {
      'k': key,
      'v': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'k = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  Future<void> deleteSetting(String key) async {
    final db = await database;
    await db.delete('app_settings', where: 'k = ?', whereArgs: [key]);
  }

  // Sync state key/value
  Future<void> setSyncState(String key, String value) async {
    final db = await database;
    await db.insert('sync_state', {
      'k': key,
      'v': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getSyncState(String key) async {
    final db = await database;
    final rows = await db.query(
      'sync_state',
      where: 'k = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  AppUserModel _userFromRow(Map<String, dynamic> row) => AppUserModel(
    id: row['id'] as String,
    username: row['username'] as String,
    displayName: row['display_name'] as String,
    role: row['role'] as String,
    plan: row['plan'] as String,
    isDemo: (row['is_demo'] as int? ?? 0) == 1,
    createdAt: row['created_at'] as int,
    updatedAt: row['updated_at'] as int,
    version: row['version'] as int? ?? 1,
  );
}
