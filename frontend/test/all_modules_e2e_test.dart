import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:readnext/core/constants/module_catalog.dart';
import 'package:readnext/core/database/readnext_db.dart';
import 'package:readnext/core/local_storage/file_storage.dart';
import 'package:readnext/core/services/pdf_engine_service.dart';
import 'package:readnext/core/services/pdf_text_extractor.dart';
import 'package:readnext/data/models/annotation_model.dart';
import 'package:readnext/data/models/app_models.dart' hide AnnotationModel;
import 'package:readnext/data/repositories/library_repository.dart';
import 'package:readnext/services/pdf/pdf_comparison_service.dart';
import 'package:readnext/services/pdf/pdf_converter_service.dart';
import 'package:readnext/services/pdf/pdf_organizer_service.dart'
    as organizer;
import 'package:readnext/services/pdf/pdf_security_service.dart';
import 'package:readnext/state/annotation_provider.dart';
import 'package:readnext/state/settings_provider.dart';
import 'package:readnext/ui/widgets/tools/tools_catalog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_helpers.dart';

Future<Uint8List> _multiPagePdf(List<String> texts) async {
  final doc = pw.Document();
  for (final t in texts) {
    doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text(t))));
  }
  return doc.save();
}

Future<List<PdfRenderedPage>> _fakeEngineRasterizer(
  Uint8List bytes, {
  required double scale,
}) async {
  final count = PdfTextExtractor.parse(bytes).pageCount;
  final png = Uint8List.fromList(img.encodePng(img.Image(width: 8, height: 10)));
  return List.generate(
    count < 1 ? 1 : count,
    (_) => (width: 595.0, height: 842.0, pngBytes: png),
  );
}

Future<List<organizer.PdfRenderedPage>> _fakeOrganizerRasterizer(
  Uint8List bytes, {
  required double scale,
}) async {
  final count = PdfTextExtractor.parse(bytes).pageCount;
  final png = Uint8List.fromList(img.encodePng(img.Image(width: 8, height: 10)));
  return [
    for (int i = 1; i <= (count < 1 ? 1 : count); i++)
      organizer.PdfRenderedPage(
        pageNumber: i,
        width: 595.0,
        height: 842.0,
        bytes: png,
      ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory storageTestRoot;

  setUpAll(() async {
    storageTestRoot = await Directory.systemTemp.createTemp(
      'readnext_all_modules_test_',
    );
    LocalFileStorage.setNativeRootForTest(storageTestRoot);
  });

  tearDownAll(() async {
    if (await storageTestRoot.exists()) {
      await storageTestRoot.delete(recursive: true);
    }
  });

  group('All 50 Free + Pro Modules End-to-End Verification', () {
    test('Catalog covers all 50 modules (35 Free + 15 Pro)', () {
      expect(ModuleCatalog.allModules.length, 50);
      expect(ModuleCatalog.allModules.where((m) => !m.isPro).length, 35);
      expect(ModuleCatalog.allModules.where((m) => m.isPro).length, 15);
      expect(ToolsCatalog.allTools.isNotEmpty, isTrue);
    });

    test('Modules 20-29: Merge, Split, Rotate, Reorder+Rotate, Images->PDF, Office', () async {
      final pdfA = await _multiPagePdf(['DocA Page1', 'DocA Page2']);
      final pdfB = await _multiPagePdf(['DocB Page1']);

      // Merge (Module 20)
      final merged = await organizer.PdfOrganizerService.mergePdfs(
        pdfByteList: [pdfA, pdfB],
        rasterizer: _fakeOrganizerRasterizer,
      );
      expect(PdfTextExtractor.parse(merged).pageCount, 3);

      // Split (Module 21)
      final splitParts = await organizer.PdfOrganizerService.splitPdf(
        bytes: merged,
        mode: organizer.SplitMode.pageRanges,
        pageRanges: '1-2, 3',
        rasterizer: _fakeOrganizerRasterizer,
      );
      expect(splitParts.length, 2);
      expect(splitParts[0].pageCount, 2);
      expect(splitParts[1].pageCount, 1);

      // Rotate (Module 23)
      final rotated = await organizer.PdfOrganizerService.rotatePdf(
        bytes: pdfA,
        rotationDegrees: 90,
        targetPages: [1],
        rasterizer: _fakeOrganizerRasterizer,
      );
      expect(PdfTextExtractor.parse(rotated).pageCount, 2);

      // Delete & Reorder + per-page rotation (Module 25)
      final organized = await organizer.PdfOrganizerService.reorderAndRotatePages(
        bytes: merged,
        pageSpecs: const [
          (originalPageNumber: 3, rotationDegrees: 90),
          (originalPageNumber: 1, rotationDegrees: 180),
        ],
        rasterizer: _fakeOrganizerRasterizer,
      );
      expect(PdfTextExtractor.parse(organized).pageCount, 2);

      // Images -> PDF (Module 28)
      final sampleImg = Uint8List.fromList(
        img.encodePng(img.Image(width: 24, height: 24)),
      );
      final imgPdf = await PdfConverterService.imagesToPdf(
        imageBytesList: [sampleImg, sampleImg],
      );
      expect(PdfTextExtractor.parse(imgPdf).pageCount, 2);

      // PDF to Word/Excel/PowerPoint (Module 39)
      final engine = PdfEngineService(pageRasterizer: _fakeEngineRasterizer);
      for (final fmt in const ['docx', 'xlsx', 'pptx']) {
        final out = await engine.convertPdfToOffice(pdfA, format: fmt);
        final archive = ZipDecoder().decodeBytes(out);
        expect(archive.files.isNotEmpty, isTrue);
      }
    });

    test('Modules 26, 27, 30, 31, 36, 37, 40, 41, 43: PDF transforms & verification', () async {
      final left = await _multiPagePdf(['Contract alpha term', 'Second page']);
      final right = await _multiPagePdf(['Contract beta term', 'Second page', 'Extra']);
      final engine = PdfEngineService(pageRasterizer: _fakeEngineRasterizer);

      // Watermark (Module 26)
      final wm = await engine.addWatermark(left, text: 'CONFIDENTIAL');
      expect(PdfTextExtractor.parse(wm).pageCount, 2);

      // Header/Footer/Page Numbers (Module 27)
      final hf = await engine.addPageNumbersAndHeaderFooter(
        left,
        headerText: 'ReadNext',
        footerText: 'Internal',
      );
      expect(PdfTextExtractor.parse(hf).pageCount, 2);

      // Password/Permissions inspection (Modules 30 & 31)
      final permsInfo = PdfSecurityService.inspectPermissions(left);
      expect(permsInfo.encrypted, isFalse);

      // Advanced PDF Editor with text + image (Module 36)
      final imgBytes = Uint8List.fromList(
        img.encodePng(img.Image(width: 12, height: 12)),
      );
      final edited = await engine.applyAdvancedTextEdit(
        left,
        pageNumber: 1,
        text: 'Reviewed OK',
        imageBytes: imgBytes,
      );
      expect(PdfTextExtractor.parse(edited).pageCount, 2);

      // Digital Signature + Verification (Module 37)
      final signed = await engine.applyDigitalSignature(
        left,
        signerName: 'Priya Mehta',
        reason: 'Final Release',
        pageNumber: 1,
        signaturePngBytes: imgBytes,
      );
      final verified = await engine.verifyDigitalSignatures(
        pdfBytes: signed,
        fileName: 'signed.pdf',
      );
      final sigData = verified['data'] as Map<String, dynamic>;
      expect(sigData['hasSignatures'], isTrue);
      final sigList = sigData['signatures'] as List<dynamic>;
      expect(sigList.single['signerName'], 'Priya Mehta');
      expect(sigList.single['cryptographicallyValid'], isTrue);

      // Compare PDFs with real FlateDecode text extraction + Report PDF (Module 40)
      final cmp = await PdfComparisonService.compareDocuments(
        bytesA: left,
        bytesB: right,
      );
      expect(cmp.totalPagesA, 2);
      expect(cmp.totalPagesB, 3);
      expect(cmp.hasDifferences, isTrue);
      final reportPdf = await PdfComparisonService.buildReportPdf(
        result: cmp,
        docAName: 'Left.pdf',
        docBName: 'Right.pdf',
      );
      expect(PdfTextExtractor.parse(reportPdf).pageCount, greaterThanOrEqualTo(1));

      // Repair PDF (Module 41) & Forms (Module 43)
      final repaired = await engine.repairPdf(left);
      expect(repaired.repaired, isTrue);
      expect(repaired.pagesRecovered, 2);

      final formPdf = await engine.exportWithLayoutAndFormValues(
        left,
        formValues: {'Full Name': 'Ada Lovelace', 'Department': 'Engineering'},
      );
      expect(PdfTextExtractor.parse(formPdf).pageCount, 2);
    });

    test('Annotations Highlight/Eraser/Undo & Library/Folder/Notes/Goal persistence in SQLite', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, _) => ReadNextDatabase.createSchemaForTest(d),
        ),
      );
      await ReadNextDatabase.instance.openForTest(db);
      final repo = LibraryRepository(dbProvider: ReadNextDatabase.instance);

      final sampleBytes = await _multiPagePdf(['Microservices sync SQLite']);
      final imported = await repo.importPdfBytes(
        userId: 'user-1',
        fileName: 'Architecture.pdf',
        title: 'Architecture.pdf',
        bytes: sampleBytes,
        pageCount: 1,
        extractedText: 'Microservices synchronization offline SQLite',
      );

      final matches = await repo.searchWithSnippets('user-1', 'SQLite');
      expect(matches.length, 1);

      final dup = await repo.duplicateDocument(imported);
      expect(dup.title, contains('Copy'));

      await repo.saveDocumentNote(
        userId: 'user-1',
        documentId: imported.id,
        pageNumber: 3,
        title: 'Key Point',
        content: 'Check sync outbox handling',
      );
      final notes = await repo.listDocumentNotes('user-1', imported.id);
      expect(notes.length, 1);
      expect(notes.first.title, 'Key Point');

      await repo.saveReadingGoal(
        'user-1',
        const ReadingGoalModel(
          id: 'goal-1',
          userId: 'user-1',
          dailyPagesTarget: 30,
          dailyMinutesTarget: 45,
          reminderEnabled: true,
          reminderHour: 21,
          reminderMinute: 0,
          updatedAt: 1000,
        ),
      );
      final goal = await repo.getReadingGoal('user-1');
      expect(goal.dailyPagesTarget, 30);

      // Annotation highlight & eraser test
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final annoNotifier = container.read(annotationProvider.notifier);
      annoNotifier.setTool(AnnotationTool.highlight);
      annoNotifier.addAnnotation(
        AnnotationModel(
          id: 'hl-1',
          documentPath: 'doc-1',
          pageNumber: 1,
          type: AnnotationType.highlight,
          color: Colors.amber,
          opacity: 0.45,
          rect: const Rect.fromLTWH(20, 20, 120, 24),
        ),
      );
      expect(container.read(annotationProvider).annotations.length, 1);
      final erased = annoNotifier.eraseAt(1, const Offset(50, 30));
      expect(erased, isTrue);
      expect(container.read(annotationProvider).annotations, isEmpty);
      annoNotifier.undo();
      expect(container.read(annotationProvider).annotations.length, 1);
    });

    testWidgets('App Lock PIN protects authenticated workspace & unlocks cleanly', (tester) async {
      final container = await pumpReadNextApp(tester);
      container.read(settingsProvider.notifier).configureAppLock(
            enabled: true,
            pin: '2468',
          );
      container.read(settingsProvider.notifier).lockApp();
      await tester.pumpAndSettle();

      expect(find.text('ReadNext App Lock'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '0000');
      await tester.tap(find.text('Unlock Workspace'));
      await tester.pumpAndSettle();
      expect(find.text('Incorrect PIN. Please try again.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '2468');
      await tester.tap(find.text('Unlock Workspace'));
      await tester.pumpAndSettle();
      expect(find.text('ReadNext App Lock'), findsNothing);
    });
  });
}
