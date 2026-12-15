import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:readnext/core/database/readnext_db.dart';
import 'package:readnext/core/services/pdf_engine_service.dart';
import 'package:readnext/data/repositories/library_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('SQLite schema, local auth, library CRUD, search, and downgrade preservation', () async {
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
    final user = await ReadNextDatabase.instance.registerLocalUser(username: 'unit_user', password: 'password123');
    expect(user.plan, 'FREE');
    await expectLater(
      ReadNextDatabase.instance.registerLocalUser(username: 'unit_user', password: 'password123'),
      throwsException,
    );

    final authed = await ReadNextDatabase.instance.authenticateLocalUser('unit_user', 'password123');
    expect(authed?.id, user.id);

    // Folder, Tag, Document, Bookmark, Annotation
    final folder = await repo.saveFolder(userId: user.id, name: 'Invoices');
    final tag = await repo.saveTag(userId: user.id, name: 'Tax2026', category: 'Finance');

    final doc = await repo.importPdfBytes(
      userId: user.id,
      fileName: 'receipt.pdf',
      bytes: Uint8List.fromList('%PDF-1.4\n%%EOF'.codeUnits),
      pageCount: 2,
      folderId: folder.id,
      extractedText: 'Annual software invoice receipt',
    );
    await repo.setDocumentTags(doc, [tag.id]);
    await repo.addBookmark(userId: user.id, documentId: doc.id, pageNumber: 2, title: 'Total');
    await repo.saveAnnotation(userId: user.id, documentId: doc.id, pageNumber: 0, type: 'note', content: 'Verified');

    // Global search by extracted text & folder
    final found = await repo.listDocuments(user.id, query: 'software');
    expect(found.length, 1);
    expect(found.first.id, doc.id);

    // Simulated test payment failure keeps FREE
    await expectLater(
      repo.upgradeToPro(user.id, paymentMethod: 'TEST_VISA', simulateFailure: true),
      throwsException,
    );
    expect((await repo.getSubscription(user.id)).plan, 'FREE');

    // Successful upgrade -> downgrade preserves all data
    final proSub = await repo.upgradeToPro(user.id, paymentMethod: 'TEST_VISA', simulateFailure: false);
    expect(proSub.isPro, isTrue);

    final freeSub = await repo.downgradeToFree(user.id);
    expect(freeSub.isPro, isFalse);

    expect((await repo.listDocuments(user.id)).length, 1);
    expect((await repo.listFolders(user.id)).length, 1);
    expect((await repo.listBookmarks(user.id, doc.id)).length, 1);
    expect((await repo.listAnnotations(user.id, doc.id)).length, 1);
    expect(await repo.pendingOutboxCount(user.id), greaterThan(0));

    await db.close();
  });

  test('Images to PDF generates valid PDF bytes offline', () async {
    final engine = PdfEngineService();
    final sampleImg = img.Image(width: 64, height: 64);
    img.fill(sampleImg, color: img.ColorRgb8(37, 99, 235));
    final png = Uint8List.fromList(img.encodePng(sampleImg));

    final pdfBytes = await engine.imagesToPdf([png]);
    expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
  });
}
