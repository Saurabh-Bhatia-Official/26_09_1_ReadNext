import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img_pkg;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show Colors, Rect;
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pfx;
import 'package:readnext/data/models/annotation_model.dart';
import 'package:readnext/services/file_service.dart';
import 'package:readnext/services/pdf/pdf_converter_service.dart';
import 'package:readnext/services/pdf/pdf_export_service.dart';
import 'package:readnext/services/pdf/pdf_security_service.dart';
import 'package:readnext/services/pdf/pdfx_engine_impl.dart';

Future<Uint8List> _createRealMultiPagePdf(int count) async {
  final doc = pw.Document();
  for (int i = 1; i <= count; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: pw_pdf.PdfPageFormat.a4,
        build: (_) => pw.Center(
          child: pw.Text('ReadNext Windows Integration Page $i'),
        ),
      ),
    );
  }
  return Uint8List.fromList(await doc.save());
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Windows E2E: PDF to PNG/JPG conversion, annotated in-place Save/SaveAs, and RC4-128 Protect/Unlock',
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp('readnext_win_e2e_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final sourcePdf = await _createRealMultiPagePdf(3);
      final sourcePath =
          '${tempDir.path}${Platform.pathSeparator}working_doc.pdf';
      await FileService.writeVerifiedFile(
        bytes: sourcePdf,
        targetPath: sourcePath,
      );

      // Issue 29 + 24: Multi-page PDF -> PNG and JPG conversion + verified disk save
      final pngImages = await PdfConverterService.pdfToImages(
        pdfBytes: sourcePdf,
        format: 'png',
        qualityScale: 1.5,
      );
      expect(pngImages, hasLength(3));
      final pngDir = '${tempDir.path}${Platform.pathSeparator}png_out';
      await FileService.saveConvertedImages(
        images: [
          for (final im in pngImages) (fileName: im.fileName, bytes: im.bytes),
        ],
        formatExtension: 'png',
        targetDirectory: pngDir,
      );
      for (final im in pngImages) {
        final f = File('$pngDir${Platform.pathSeparator}${im.fileName}');
        expect(await f.exists(), isTrue);
        final decoded = img_pkg.decodePng(await f.readAsBytes());
        expect(decoded, isNotNull);
        expect(decoded!.width, greaterThan(100));
      }

      final jpgImages = await PdfConverterService.pdfToImages(
        pdfBytes: sourcePdf,
        format: 'jpg',
        pageNumbers: [1, 3],
        qualityScale: 1.5,
        jpegQuality: 85,
      );
      expect(jpgImages, hasLength(2));
      final jpgDir = '${tempDir.path}${Platform.pathSeparator}jpg_out';
      await FileService.saveConvertedImages(
        images: [
          for (final im in jpgImages) (fileName: im.fileName, bytes: im.bytes),
        ],
        formatExtension: 'jpg',
        targetDirectory: jpgDir,
      );
      for (final im in jpgImages) {
        final f = File('$jpgDir${Platform.pathSeparator}${im.fileName}');
        expect(await f.exists(), isTrue);
        final decoded = img_pkg.decodeJpg(await f.readAsBytes());
        expect(decoded, isNotNull);
      }

      // Issue 25: Open on-disk PDF via PdfxEngineImpl (must NOT lock file), annotate, save in-place, reopen
      final engine = PdfxEngineImpl();
      await engine.openFile(sourcePath);
      expect(engine.pageCount, 3);

      final annotatedBytes = await PdfExportService.exportAnnotatedPdf(
        originalBytes: engine.currentBytes!,
        annotations: [
          AnnotationModel(
            id: 'hl-1',
            documentPath: sourcePath,
            pageNumber: 1,
            type: AnnotationType.highlight,
            color: Colors.amber,
            rect: const Rect.fromLTRB(50, 100, 300, 140),
          ),
        ],
      );
      // In-place overwrite must succeed even while engine holds document open
      await PdfExportService.saveToDisk(annotatedBytes, sourcePath);
      await engine.close();

      await engine.openFile(sourcePath);
      expect(engine.pageCount, 3);
      await engine.close();

      // Issue 31: Real PDFium verification of pure-Dart RC4-128 Protect & Unlock
      final protectedBytes = await PdfSecurityService.protectPdf(
        pdfBytes: sourcePdf,
        password: 'openUser#1',
        ownerPassword: 'masterOwner#2',
        permissions: const SecurityPermissions(
          allowPrinting: false,
          allowCopying: false,
          allowModifying: false,
        ),
      );
      final protectedPath =
          '${tempDir.path}${Platform.pathSeparator}protected.pdf';
      await PdfExportService.saveToDisk(protectedBytes, protectedPath);

      // Opening encrypted PDF in PDFium without password or with wrong password must fail
      await expectLater(
        pfx.PdfDocument.openData(protectedBytes),
        throwsA(anything),
      );
      await expectLater(
        pfx.PdfDocument.openData(protectedBytes, password: 'wrongPassword'),
        throwsA(anything),
      );
      await expectLater(
        PdfSecurityService.removePassword(
          protectedBytes: protectedBytes,
          password: 'wrongPassword',
        ),
        throwsException,
      );

      // Opening with correct password succeeds in real PDFium
      final openedProtected = await pfx.PdfDocument.openData(
        protectedBytes,
        password: 'openUser#1',
      );
      expect(openedProtected.pagesCount, 3);
      await openedProtected.close();

      // Unlock with owner password produces unencrypted PDF readable without password
      final unlockedBytes = await PdfSecurityService.removePassword(
        protectedBytes: protectedBytes,
        password: 'masterOwner#2',
      );
      final unlockedPath =
          '${tempDir.path}${Platform.pathSeparator}unlocked.pdf';
      await PdfExportService.saveToDisk(unlockedBytes, unlockedPath);

      final reopenedUnlocked = await pfx.PdfDocument.openFile(unlockedPath);
      expect(reopenedUnlocked.pagesCount, 3);
      await reopenedUnlocked.close();
      expect(
        PdfSecurityService.inspectPermissions(unlockedBytes).encrypted,
        isFalse,
      );
    },
  );
}
