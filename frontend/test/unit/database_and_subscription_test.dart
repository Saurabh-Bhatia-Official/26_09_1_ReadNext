import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:async';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:readnext/core/database/readnext_db.dart';
import 'package:readnext/core/local_storage/file_storage.dart';
import 'package:readnext/core/network/api_client.dart';
import 'package:readnext/core/services/pdf_engine_service.dart';
import 'package:readnext/data/models/app_models.dart';
import 'package:readnext/data/repositories/library_repository.dart';
import 'package:readnext/presentation/providers/app_providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory storageTestRoot;

  setUpAll(() async {
    storageTestRoot = await Directory.systemTemp.createTemp(
      'readnext_storage_test_',
    );
    LocalFileStorage.setNativeRootForTest(storageTestRoot);
  });

  tearDownAll(() async {
    await storageTestRoot.delete(recursive: true);
  });

  test(
    'SQLite schema, local auth, library CRUD, search, and downgrade preservation',
    () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, _) => ReadNextDatabase.createSchemaForTest(d),
        ),
      );
      await ReadNextDatabase.instance.openForTest(db);
      final repo = LibraryRepository(dbProvider: ReadNextDatabase.instance);

      // Register & duplicate rejection
      final user = await ReadNextDatabase.instance.registerLocalUser(
        username: 'unit_user',
        password: 'password123',
      );
      expect(user.plan, 'FREE');
      await expectLater(
        ReadNextDatabase.instance.registerLocalUser(
          username: 'unit_user',
          password: 'password123',
        ),
        throwsException,
      );

      final authed = await ReadNextDatabase.instance.authenticateLocalUser(
        'unit_user',
        'password123',
      );
      expect(authed?.id, user.id);

      // Folder, Tag, Document, Bookmark, Annotation
      final folder = await repo.saveFolder(userId: user.id, name: 'Invoices');
      final tag = await repo.saveTag(
        userId: user.id,
        name: 'Tax2026',
        category: 'Finance',
      );

      final pdfBytes = Uint8List.fromList('%PDF-1.4\n%%EOF'.codeUnits);
      var doc = await repo.importPdfBytes(
        userId: user.id,
        fileName: 'receipt.pdf',
        bytes: pdfBytes,
        pageCount: 2,
        folderId: folder.id,
        extractedText: 'Annual software invoice receipt',
      );
      final duplicate = await repo.importPdfBytes(
        userId: user.id,
        fileName: 'renamed-copy.pdf',
        bytes: Uint8List.fromList('%PDF-1.4\n%%EOF'.codeUnits),
        pageCount: 2,
      );
      expect(duplicate.id, doc.id);
      await LocalFileStorage.deleteBytes(
        doc.storageKey,
        localPath: doc.localPath,
      );
      final repairedDuplicate = await repo.importPdfBytes(
        userId: user.id,
        fileName: 'receipt-renamed.pdf',
        bytes: pdfBytes,
        pageCount: 2,
        extractedText: 'Rebuilt searchable PDF text with software receipt',
      );
      expect(repairedDuplicate.id, doc.id);
      expect(
        await LocalFileStorage.readBytes(
          repairedDuplicate.storageKey,
          localPath: repairedDuplicate.localPath,
        ),
        orderedEquals(pdfBytes),
      );
      expect(
        await repo.getDocumentTextIndex(doc.id),
        'Rebuilt searchable PDF text with software receipt',
      );
      await repo.setDocumentTags(doc, [tag.id]);
      expect((await repo.listTags(user.id)).single.category, 'Finance');
      expect(
        (await repo.listDocuments(user.id, tagId: tag.id)).single.id,
        doc.id,
      );
      expect(
        (await repo.listDocuments(user.id, query: 'Invoices')).single.id,
        doc.id,
      );
      expect(
        (await repo.listDocuments(user.id, query: 'Tax2026')).single.id,
        doc.id,
      );
      doc = (await repo.listDocuments(user.id)).single;
      await repo.updateDocument(doc.copyWith(isFavorite: true, isPinned: true));
      doc = (await repo.listDocuments(user.id)).single;
      expect(
        (await repo.listDocuments(user.id, onlyFavorites: true)).single.id,
        doc.id,
      );
      expect(doc.isPinned, isTrue);
      await repo.softDeleteDocument(doc);
      expect(await repo.listDocuments(user.id), isEmpty);
      final trashed = await repo.listDocuments(user.id, onlyTrash: true);
      expect(trashed.single.id, doc.id);
      await repo.restoreDocument(trashed.single);
      doc = (await repo.listDocuments(user.id)).single;
      expect(doc.isFavorite, isTrue);
      await repo.addBookmark(
        userId: user.id,
        documentId: doc.id,
        pageNumber: 2,
        title: 'Total',
      );
      await repo.saveAnnotation(
        userId: user.id,
        documentId: doc.id,
        pageNumber: 0,
        type: 'note',
        content: 'Verified',
      );
      expect(await repo.undoAnnotation(user.id, doc.id), isTrue);
      expect(await repo.listAnnotations(user.id, doc.id), isEmpty);
      expect(await repo.redoAnnotation(user.id, doc.id), isTrue);
      expect((await repo.listAnnotations(user.id, doc.id)).length, 1);
      final annotation = (await repo.listAnnotations(user.id, doc.id)).single;
      await repo.deleteAnnotation(user.id, annotation.id);
      expect(await repo.undoAnnotation(user.id, doc.id), isTrue);
      expect((await repo.listAnnotations(user.id, doc.id)).length, 1);
      expect(await repo.redoAnnotation(user.id, doc.id), isTrue);
      expect(await repo.listAnnotations(user.id, doc.id), isEmpty);
      expect(await repo.undoAnnotation(user.id, doc.id), isTrue);

      // Global search by extracted text & folder
      final found = await repo.listDocuments(user.id, query: 'SOFTWARE');
      expect(found.length, 1);
      expect(found.first.id, doc.id);

      // Simulated test payment failure keeps FREE
      await expectLater(
        repo.upgradeToPro(
          user.id,
          paymentMethod: 'TEST_VISA',
          simulateFailure: true,
        ),
        throwsException,
      );
      expect((await repo.getSubscription(user.id)).plan, 'FREE');

      // Successful upgrade -> downgrade preserves all data
      final proSub = await repo.upgradeToPro(
        user.id,
        paymentMethod: 'TEST_VISA',
        simulateFailure: false,
      );
      expect(proSub.isPro, isTrue);

      final freeSub = await repo.downgradeToFree(user.id);
      expect(freeSub.isPro, isFalse);

      expect((await repo.listDocuments(user.id)).length, 1);
      expect((await repo.listFolders(user.id)).length, 1);
      expect((await repo.listBookmarks(user.id, doc.id)).length, 1);
      expect((await repo.listAnnotations(user.id, doc.id)).length, 1);
      expect(await repo.pendingOutboxCount(user.id), greaterThan(0));

      final note = await repo.saveNote(
        userId: user.id,
        title: 'Offline',
        content: 'Saved without internet',
      );
      expect((await repo.listNotes(user.id)).single.id, note.id);
      await repo.saveNote(
        userId: user.id,
        id: note.id,
        title: 'Updated offline',
        content: 'Still local',
      );
      expect((await repo.listNotes(user.id)).single.title, 'Updated offline');
      await repo.deleteNote(user.id, note.id);
      expect(await repo.listNotes(user.id), isEmpty);

      final parent = await repo.saveFolder(userId: user.id, name: 'Parent');
      final child = await repo.saveFolder(
        userId: user.id,
        parentId: parent.id,
        name: 'Child',
      );
      final nestedDoc = await repo.importPdfBytes(
        userId: user.id,
        fileName: 'nested.pdf',
        bytes: Uint8List.fromList('%PDF-1.4\nunique'.codeUnits),
        pageCount: 1,
        folderId: child.id,
      );
      await repo.deleteFolder(user.id, parent.id);
      final movedOut = (await repo.listDocuments(
        user.id,
      )).firstWhere((item) => item.id == nestedDoc.id);
      expect(movedOut.folderId, isNull);
      expect(
        (await repo.listFolders(user.id)).any((item) => item.id == child.id),
        isFalse,
      );

      // Offline outbox coalescing preserves base_version across multiple edits
      final f2 = await repo.saveFolder(userId: user.id, name: 'Receipts');
      await repo.saveFolder(userId: user.id, id: f2.id, name: 'Receipts v2');
      await repo.saveFolder(userId: user.id, id: f2.id, name: 'Receipts v3');
      final outboxRows = await repo.pendingOutbox(user.id);
      final f2Outbox = outboxRows
          .where((r) => r['entity_id'] == f2.id)
          .toList();
      expect(f2Outbox.length, 1);
      expect(f2Outbox.first['base_version'], 0);

      // markOpened updates reading progress and queues sync
      await repo.markOpened(doc, 2);
      final reopened = (await repo.listDocuments(
        user.id,
      )).firstWhere((d) => d.id == doc.id);
      expect(reopened.lastPage, 2);
      expect(reopened.readingProgress, 1.0);
      expect(await repo.listDocuments(user.id, onlyRecent: true), isNotEmpty);
      await repo.clearRecentHistory(user.id);
      expect(await repo.listDocuments(user.id, onlyRecent: true), isEmpty);
      final recentHistorySync = (await repo.pendingOutbox(
        user.id,
      )).singleWhere((row) => row['entity_id'] == doc.id);
      expect(
        (jsonDecode(recentHistorySync['payload_json'] as String)
            as Map<String, dynamic>)['lastOpenedAt'],
        isNull,
      );

      // Offline-to-online username migration in upsertSyncedUser
      await ReadNextDatabase.instance.upsertSyncedUser(
        user.copyWith(displayName: 'Migrated User'),
        passwordForLocalCache: 'newpass123',
      );
      final migrated = await ReadNextDatabase.instance.authenticateLocalUser(
        'unit_user',
        'newpass123',
      );
      expect(migrated?.displayName, 'Migrated User');

      // Demo user seeds cleanly
      final demo = await ReadNextDatabase.instance.getOrCreateDemoUser();
      expect(demo.isDemo, isTrue);
      expect(
        (await repo.listDocuments(demo.id)).length,
        greaterThanOrEqualTo(2),
      );

      await db.close();
    },
  );

  test('Images to PDF generates valid PDF bytes offline', () async {
    final engine = PdfEngineService();
    final sampleImg = img.Image(width: 64, height: 64);
    img.fill(sampleImg, color: img.ColorRgb8(37, 99, 235));
    final png = Uint8List.fromList(img.encodePng(sampleImg));

    final pdfBytes = await engine.imagesToPdf([png]);
    expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
  });

  test(
    'Pro appearance customization persists and restores saved preferences',
    () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, _) => ReadNextDatabase.createSchemaForTest(d),
        ),
      );
      await ReadNextDatabase.instance.openForTest(db);
      final accent = Color(0xFF7C3AED);
      final container = ProviderContainer(
        overrides: [dbProvider.overrideWithValue(ReadNextDatabase.instance)],
      );
      final appearance = container.read(appearanceProvider.notifier);

      await appearance.setCustomAccent(accent);
      await appearance.setFontScale(1.15);
      await appearance.setCompactDashboard(true);
      expect(container.read(appearanceProvider).customSeedColor, accent);
      expect(container.read(appearanceProvider).fontScale, 1.15);
      expect(container.read(appearanceProvider).compactDashboard, isTrue);
      container.dispose();

      final restored = ProviderContainer(
        overrides: [dbProvider.overrideWithValue(ReadNextDatabase.instance)],
      );
      final loaded = Completer<void>();
      final subscription = restored.listen(appearanceProvider, (_, state) {
        if (state.customSeedColor == accent &&
            state.fontScale == 1.15 &&
            state.compactDashboard) {
          if (!loaded.isCompleted) loaded.complete();
        }
      });
      await loaded.future.timeout(const Duration(seconds: 2));
      subscription.close();
      restored.dispose();
      await db.close();
    },
  );

  test(
    'online password changes update the backend and local credential cache',
    () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, _) => ReadNextDatabase.createSchemaForTest(d),
        ),
      );
      await ReadNextDatabase.instance.openForTest(db);
      final user = await ReadNextDatabase.instance.registerLocalUser(
        username: 'password_sync_user',
        password: 'oldpass123',
      );
      var requestReceived = false;
      final api = ApiClient(
        client: MockClient((request) async {
          requestReceived = true;
          expect(request.url.path, '/api/auth/change-password');
          expect(request.headers['authorization'], 'Bearer session-token');
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Password updated successfully',
              'data': null,
            }),
            200,
          );
        }),
        baseUrl: 'http://localhost:8086/api',
      )..setToken('session-token');
      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(ReadNextDatabase.instance),
          apiClientProvider.overrideWithValue(api),
          authProvider.overrideWith(() => _SeededAuthController(user)),
        ],
      );

      final changed = await container
          .read(authProvider.notifier)
          .changePassword(
            currentPassword: 'oldpass123',
            newPassword: 'newpass123',
          );

      expect(changed, isTrue);
      expect(requestReceived, isTrue);
      expect(
        await ReadNextDatabase.instance.authenticateLocalUser(
          'password_sync_user',
          'newpass123',
        ),
        isNotNull,
      );
      container.dispose();
      await db.close();
    },
  );
}

class _SeededAuthController extends AuthController {
  _SeededAuthController(this.user);

  final AppUserModel user;

  @override
  AuthState build() => AuthState(user: user);
}
