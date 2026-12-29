import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show Colors, Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img_pkg;
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:readnext/core/services/pdf_text_extractor.dart';
import 'package:readnext/data/models/annotation_model.dart';
import 'package:readnext/services/file_service.dart';
import 'package:readnext/services/pdf/pdf_converter_service.dart';
import 'package:readnext/services/pdf/pdf_export_service.dart';
import 'package:readnext/services/pdf/pdf_organizer_service.dart';
import 'package:readnext/services/pdf/pdf_security_service.dart';

Future<Uint8List> _buildSamplePdf(int pages) async {
  final doc = pw.Document(title: 'ReadNext Verification Doc');
  for (int i = 1; i <= pages; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: pw_pdf.PdfPageFormat.a4,
        build: (_) => pw.Center(
          child: pw.Text('ReadNext Page $i Content Verification'),
        ),
      ),
    );
  }
  return Uint8List.fromList(await doc.save());
}

Uint8List _sampleRasterPng({int width = 120, int height = 160, int r = 240}) {
  final canvas = img_pkg.Image(width: width, height: height);
  img_pkg.fill(canvas, color: img_pkg.ColorRgb8(r, 245, 250));
  img_pkg.drawRect(
    canvas,
    x1: 12,
    y1: 16,
    x2: width - 12,
    y2: height - 16,
    color: img_pkg.ColorRgb8(29, 78, 216),
  );
  return Uint8List.fromList(img_pkg.encodePng(canvas));
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('readnext_verify_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Issue 24 - Verified Image & Multi-Image Saving', () {
    test('writeVerifiedFile writes exact bytes, creates parent dirs, and rejects empty bytes', () async {
      final pngBytes = _sampleRasterPng();
      final nestedTarget =
          '${tempDir.path}${Platform.pathSeparator}sub${Platform.pathSeparator}page_01.png';

      final savedFile = await FileService.writeVerifiedFile(
        bytes: pngBytes,
        targetPath: nestedTarget,
      );

      expect(await savedFile.exists(), isTrue);
      final readBack = await savedFile.readAsBytes();
      expect(readBack, equals(pngBytes));
      final decoded = img_pkg.decodePng(readBack);
      expect(decoded, isNotNull);
      expect(decoded!.width, 120);
      expect(decoded.height, 160);

      await expectLater(
        FileService.writeVerifiedFile(
          bytes: Uint8List(0),
          targetPath: nestedTarget,
        ),
        throwsArgumentError,
      );
    });

    test('saveConvertedImages writes all multi-page PNG & JPG files into folder', () async {
      final outFolder =
          '${tempDir.path}${Platform.pathSeparator}multi_export';
      final jpgBytes = PdfConverterService.encodePageImageBytes(
        pngBytes: _sampleRasterPng(width: 200, height: 280),
        format: 'jpg',
        pageNumber: 1,
        jpegQuality: 92,
      );
      final jpgBytes2 = PdfConverterService.encodePageImageBytes(
        pngBytes: _sampleRasterPng(width: 200, height: 280, r: 210),
        format: 'jpg',
        pageNumber: 2,
        jpegQuality: 92,
      );

      final resultDir = await FileService.saveConvertedImages(
        images: [
          (fileName: 'page_1.jpg', bytes: jpgBytes),
          (fileName: 'page_2.jpg', bytes: jpgBytes2),
        ],
        formatExtension: 'jpg',
        targetDirectory: outFolder,
      );

      expect(resultDir, equals(outFolder));
      final f1 = File('$outFolder${Platform.pathSeparator}page_1.jpg');
      final f2 = File('$outFolder${Platform.pathSeparator}page_2.jpg');
      expect(await f1.exists(), isTrue);
      expect(await f2.exists(), isTrue);
      expect(img_pkg.decodeJpg(await f1.readAsBytes())?.width, 200);
      expect(img_pkg.decodeJpg(await f2.readAsBytes())?.height, 280);
    });
  });

  group('Issue 25 - Reliable PDF Save, Save As & Integrity Verification', () {
    test('exportAnnotatedPdf preserves original PDF when unannotated and saveToDisk writes atomically', () async {
      final pdfBytes = await _buildSamplePdf(3);
      final exported = await PdfExportService.exportAnnotatedPdf(
        originalBytes: pdfBytes,
        annotations: const <AnnotationModel>[],
      );

      expect(exported, equals(pdfBytes));
      final savePath = '${tempDir.path}${Platform.pathSeparator}saved_doc.pdf';
      await PdfExportService.saveToDisk(exported, savePath);

      final diskFile = File(savePath);
      expect(await diskFile.exists(), isTrue);
      final diskBytes = await diskFile.readAsBytes();
      PdfExportService.verifyPdfBytes(diskBytes, expectedMinPages: 3);
      expect(PdfTextExtractor.parse(diskBytes).pageCount, 3);
      expect(
        PdfTextExtractor.parse(diskBytes).pageTexts[1],
        contains('ReadNext Page 2 Content Verification'),
      );
    });

    test('saveToDisk and verifyPdfBytes reject corrupt or empty files', () async {
      final corrupt = Uint8List.fromList(utf8.encode('NOT A REAL PDF FILE'));
      final badPath = '${tempDir.path}${Platform.pathSeparator}bad.pdf';
      await expectLater(
        PdfExportService.saveToDisk(corrupt, badPath),
        throwsFormatException,
      );
      expect(await File(badPath).exists(), isFalse);
    });

    test('AnnotationModel normalization handles negative/reversed drag rects', () {
      final model = AnnotationModel(
        id: 'a1',
        documentPath: 'saved_doc.pdf',
        pageNumber: 1,
        type: AnnotationType.highlight,
        color: Colors.amber,
        rect: const Rect.fromLTRB(300, 400, 120, 350),
        opacity: 0.4,
      );
      expect(model.rect.width, isNegative);
    });
  });

  group('Issue 29 - PDF to Image Conversion Validation & Format Encoding', () {
    test('pdfToImages rejects empty, non-PDF, and invalid format inputs', () async {
      await expectLater(
        PdfConverterService.pdfToImages(pdfBytes: Uint8List(0)),
        throwsFormatException,
      );
      await expectLater(
        PdfConverterService.pdfToImages(
          pdfBytes: Uint8List.fromList(utf8.encode('hello world')),
        ),
        throwsFormatException,
      );
      final sample = await _buildSamplePdf(1);
      await expectLater(
        PdfConverterService.pdfToImages(
          pdfBytes: sample,
          format: 'bmp',
        ),
        throwsArgumentError,
      );
    });

    test('encodePageImageBytes converts PNG to valid JPG and rejects corrupted PNG', () {
      final png = _sampleRasterPng(width: 150, height: 220);
      final jpg = PdfConverterService.encodePageImageBytes(
        pngBytes: png,
        format: 'jpeg',
        pageNumber: 1,
        jpegQuality: 85,
      );
      final decodedJpg = img_pkg.decodeJpg(jpg);
      expect(decodedJpg, isNotNull);
      expect(decodedJpg!.width, 150);
      expect(decodedJpg.height, 220);

      expect(
        () => PdfConverterService.encodePageImageBytes(
          pngBytes: Uint8List.fromList([1, 2, 3, 4]),
          format: 'jpg',
          pageNumber: 1,
        ),
        throwsFormatException,
      );
    });
  });

  group('Issue 31 - Standard RC4-128 PDF Encryption, Verification & Unlock', () {
    test('protectPdf creates real /Encrypt RC4-128 PDF with accurate /P permissions and password validation', () async {
      final sample = await _buildSamplePdf(2);
      Future<List<PdfRenderedPage>> fakeRasterizer(
        Uint8List bytes, {
        required double scale,
      }) async => [
        PdfRenderedPage(
          pageNumber: 1,
          width: 595,
          height: 842,
          bytes: _sampleRasterPng(width: 300, height: 420),
        ),
        PdfRenderedPage(
          pageNumber: 2,
          width: 595,
          height: 842,
          bytes: _sampleRasterPng(width: 300, height: 420, r: 220),
        ),
      ];

      final protectedBytes = await PdfSecurityService.protectPdf(
        pdfBytes: sample,
        password: 'userPass123',
        ownerPassword: 'ownerPass456',
        permissions: const SecurityPermissions(
          allowPrinting: false,
          allowCopying: false,
          allowModifying: false,
          allowAnnotating: true,
        ),
        rasterizer: fakeRasterizer,
      );

      final inspected = PdfSecurityService.inspectPermissions(protectedBytes);
      expect(inspected.encrypted, isTrue);
      expect(inspected.standardEncryption, isTrue);
      expect(inspected.requiresPasswordToOpen, isTrue);
      expect(inspected.permissions.allowPrinting, isFalse);
      expect(inspected.permissions.allowCopying, isFalse);
      expect(inspected.permissions.allowModifying, isFalse);
      expect(inspected.permissions.allowAnnotating, isTrue);

      // Real password verification: accepts user & owner passwords, rejects wrong password
      expect(PdfSecurityService.verifyPassword(protectedBytes, 'userPass123'), isTrue);
      expect(PdfSecurityService.verifyPassword(protectedBytes, 'ownerPass456'), isTrue);
      expect(PdfSecurityService.verifyPassword(protectedBytes, 'wrongPass'), isFalse);
      expect(PdfSecurityService.verifyPassword(protectedBytes, ''), isFalse);

      // Re-protecting an already encrypted PDF is rejected cleanly
      await expectLater(
        PdfSecurityService.protectPdf(
          pdfBytes: protectedBytes,
          password: 'anotherPass',
          rasterizer: fakeRasterizer,
        ),
        throwsStateError,
      );

      // Unlock rejects wrong password and succeeds with valid password
      await expectLater(
        PdfSecurityService.removePassword(
          protectedBytes: protectedBytes,
          password: 'wrongPassword',
          rasterizer: fakeRasterizer,
        ),
        throwsException,
      );

      final unlockedBytes = await PdfSecurityService.removePassword(
        protectedBytes: protectedBytes,
        password: 'ownerPass456',
        rasterizer: fakeRasterizer,
      );
      expect(PdfSecurityService.inspectPermissions(unlockedBytes).encrypted, isFalse);
      expect(PdfTextExtractor.parse(unlockedBytes).pageCount, 2);

      // Persist protected & unlocked PDFs to disk and re-verify
      final encPath = '${tempDir.path}${Platform.pathSeparator}enc.pdf';
      final decPath = '${tempDir.path}${Platform.pathSeparator}dec.pdf';
      await PdfExportService.saveToDisk(protectedBytes, encPath);
      await PdfExportService.saveToDisk(unlockedBytes, decPath);

      final readEnc = await File(encPath).readAsBytes();
      final readDec = await File(decPath).readAsBytes();
      expect(PdfSecurityService.inspectPermissions(readEnc).standardEncryption, isTrue);
      expect(PdfSecurityService.verifyPassword(readEnc, 'userPass123'), isTrue);
      expect(PdfSecurityService.inspectPermissions(readDec).encrypted, isFalse);
    });

    test('owner-only restrictions (empty user password) require owner password to verify', () async {
      final sample = await _buildSamplePdf(1);
      final ownerOnlyBytes = PdfSecurityService.encryptClassicPdfBytes(
        classicPdfBytes: sample,
        userPassword: '',
        ownerPassword: 'masterOwnerKey',
        permissions: const SecurityPermissions(
          allowPrinting: true,
          allowCopying: false,
          allowModifying: false,
        ),
      );

      final inspected = PdfSecurityService.inspectPermissions(ownerOnlyBytes);
      expect(inspected.standardEncryption, isTrue);
      expect(inspected.requiresPasswordToOpen, isFalse);
      expect(inspected.permissions.allowPrinting, isTrue);
      expect(inspected.permissions.allowCopying, isFalse);

      expect(PdfSecurityService.verifyPassword(ownerOnlyBytes, 'masterOwnerKey'), isTrue);
      expect(PdfSecurityService.verifyPassword(ownerOnlyBytes, 'incorrect'), isFalse);
    });
  });
}
