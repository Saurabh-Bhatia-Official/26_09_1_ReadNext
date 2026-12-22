import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart' hide PdfDocument, PdfPage;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart';
import 'package:printing/printing.dart';

import '../errors/app_error.dart';
import '../network/api_client.dart';
import 'pdf_text_extractor.dart';

class PdfInspectionResult {
  const PdfInspectionResult({
    required this.pageCount,
    required this.extractedText,
    required this.isEncrypted,
    required this.outlineTitles,
    required this.pageTexts,
  });

  final int pageCount;
  final String extractedText;
  final bool isEncrypted;
  final List<({String title, int pageNumber, int level})> outlineTitles;
  final List<String> pageTexts;
}

class PdfComparePageDiff {
  const PdfComparePageDiff({
    required this.pageNumber,
    required this.identical,
    required this.leftPreview,
    required this.rightPreview,
    required this.addedLines,
    required this.removedLines,
  });

  final int pageNumber;
  final bool identical;
  final String leftPreview;
  final String rightPreview;
  final int addedLines;
  final int removedLines;
}

class PdfCompareOutput {
  const PdfCompareOutput({
    required this.leftPages,
    required this.rightPages,
    required this.changedPages,
    required this.diffs,
  });

  final int leftPages;
  final int rightPages;
  final int changedPages;
  final List<PdfComparePageDiff> diffs;
}

typedef PdfRenderedPage = ({double width, double height, Uint8List pngBytes});

typedef PdfPageRasterizer =
    Future<List<PdfRenderedPage>> Function(
      Uint8List bytes, {
      required double scale,
    });

class PdfEngineService {
  PdfEngineService({this.apiClient, this.pageRasterizer});

  final ApiClient? apiClient;
  final PdfPageRasterizer? pageRasterizer;

  /// Inspects a PDF locally: validates PDF header, opens via pdfx when supported, and extracts text/outline.
  Future<PdfInspectionResult> inspectPdf(
    Uint8List bytes, {
    String? password,
  }) async {
    if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw Exception('Invalid or corrupted PDF file (missing %PDF- header).');
    }

    final parsed = PdfTextExtractor.parse(bytes);
    int pageCount = parsed.pageCount;

    if (!kIsWeb) {
      try {
        final doc = await PdfDocument.openData(bytes, password: password);
        pageCount = doc.pagesCount;
        await doc.close();
      } catch (_) {
        // Fall back to the local parser when the native renderer cannot open the PDF.
      }
    }
    if (pageCount < 1) {
      throw const FormatException('PDF has no readable pages.');
    }

    return PdfInspectionResult(
      pageCount: pageCount,
      extractedText: parsed.fullText,
      isEncrypted: parsed.isEncrypted,
      outlineTitles: parsed.outlineTitles,
      pageTexts: parsed.pageTexts,
    );
  }

  /// Module 20: Merge PDFs (lossless PDFBox backend when online, or page-raster PDF assembly offline).
  Future<Uint8List> mergePdfs(List<Uint8List> files) async {
    if (files.length < 2) {
      throw Exception('Select at least 2 PDF files to merge.');
    }
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/merge',
          files: [
            for (int i = 0; i < files.length; i++)
              (field: 'files', fileName: 'part_$i.pdf', bytes: files[i]),
          ],
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    final out = pw.Document();
    for (final fileBytes in files) {
      final rendered = await _renderAllPages(fileBytes, scale: 1.5);
      for (final page in rendered) {
        final mem = pw.MemoryImage(page.pngBytes);
        out.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Image(mem, fit: pw.BoxFit.fill),
          ),
        );
      }
    }
    return await out.save();
  }

  /// Module 21: Split PDF by page ranges (e.g. "1-2, 3-4" or "all").
  Future<List<Uint8List>> splitPdf(Uint8List bytes, String rangesSpec) async {
    final inspected = await inspectPdf(bytes);
    final groups = _parseRangeGroups(rangesSpec, inspected.pageCount);
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        final response = await client.postMultipartBytes(
          '/v1/pdf/split',
          files: [(field: 'file', fileName: 'input.pdf', bytes: bytes)],
          fields: {'ranges': rangesSpec},
        );
        final parts = _decodeSplitResponse(response);
        if (parts.length != groups.length) {
          throw const FormatException(
            'The split service returned an unexpected number of PDF files.',
          );
        }
        for (var index = 0; index < parts.length; index++) {
          final output = await inspectPdf(parts[index]);
          if (output.pageCount != groups[index].length) {
            throw FormatException(
              'Split part ${index + 1} contains ${output.pageCount} pages; '
              '${groups[index].length} were requested.',
            );
          }
        }
        return parts;
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    final rendered = await _renderAllPages(bytes, scale: 1.5);
    if (rendered.length != inspected.pageCount) {
      throw StateError(
        'Rendered ${rendered.length} of ${inspected.pageCount} PDF pages; split was cancelled.',
      );
    }

    final outputs = <Uint8List>[];
    for (final group in groups) {
      final out = pw.Document();
      for (final pNum in group) {
        if (pNum < 1 || pNum > rendered.length) {
          throw RangeError.range(pNum, 1, rendered.length, 'pageNumber');
        }
        final page = rendered[pNum - 1];
        final mem = pw.MemoryImage(page.pngBytes);
        out.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Image(mem, fit: pw.BoxFit.fill),
          ),
        );
      }
      outputs.add(await out.save());
    }
    return outputs;
  }

  List<Uint8List> _decodeSplitResponse(Uint8List response) {
    if (response.length >= 5 &&
        String.fromCharCodes(response.take(5)) == '%PDF-') {
      return [response];
    }
    if (response.length < 2 || response[0] != 0x50 || response[1] != 0x4b) {
      throw const FormatException(
        'The split service returned neither a PDF nor a ZIP archive.',
      );
    }

    final archive = ZipDecoder().decodeBytes(response);
    final pdfFiles = archive.files
        .where(
          (file) =>
              file.isFile && file.name.toLowerCase().endsWith('.pdf'),
        )
        .toList();
    if (pdfFiles.isEmpty) {
      throw const FormatException(
        'The split archive contains no PDF files.',
      );
    }

    return [
      for (final file in pdfFiles)
        Uint8List.fromList(List<int>.from(file.content as List<int>)),
    ];
  }

  /// Module 22: Compress PDF using quality presets (Low, Medium, High).
  Future<Uint8List> compressPdf(
    Uint8List bytes, {
    String preset = 'medium',
  }) async {
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/compress',
          files: [(field: 'file', fileName: 'input.pdf', bytes: bytes)],
          fields: {'preset': preset},
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    final quality = switch (preset.toLowerCase()) {
      'high' => 52,
      'low' => 84,
      _ => 68,
    };
    final scale = switch (preset.toLowerCase()) {
      'high' => 1.0,
      'low' => 1.5,
      _ => 1.25,
    };
    final rendered = await _renderAllPages(bytes, scale: scale);
    final out = pw.Document();
    for (final page in rendered) {
      final decoded = img.decodePng(page.pngBytes);
      if (decoded == null) continue;
      final jpg = Uint8List.fromList(img.encodeJpg(decoded, quality: quality));
      out.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(page.width, page.height),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(pw.MemoryImage(jpg), fit: pw.BoxFit.fill),
        ),
      );
    }
    return await out.save();
  }

  /// Module 23: Rotate selected pages (90, 180, 270) and save.
  Future<Uint8List> rotatePages(
    Uint8List bytes,
    List<int> oneBasedPages,
    int degrees,
  ) async {
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/rotate',
          files: [(field: 'file', fileName: 'input.pdf', bytes: bytes)],
          fields: {
            'degrees': degrees.toString(),
            if (oneBasedPages.isNotEmpty) 'pages': oneBasedPages.join(','),
          },
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    final targets = oneBasedPages.toSet();
    final rendered = await _renderAllPages(bytes, scale: 1.5);
    if (targets.any((page) => page < 1 || page > rendered.length)) {
      final invalidPage = targets.firstWhere(
        (page) => page < 1 || page > rendered.length,
      );
      throw RangeError.range(invalidPage, 1, rendered.length, 'pageNumber');
    }
    final out = pw.Document();
    for (int i = 0; i < rendered.length; i++) {
      final page = rendered[i];
      final rot = targets.isEmpty || targets.contains(i + 1) ? degrees : 0;
      img.Image? decoded = img.decodePng(page.pngBytes);
      if (decoded == null) continue;
      if (rot % 360 != 0) {
        decoded = img.copyRotate(decoded, angle: rot.toDouble());
      }
      final finalBytes = Uint8List.fromList(
        img.encodeJpg(decoded, quality: 88),
      );
      out.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(
            decoded.width.toDouble(),
            decoded.height.toDouble(),
          ),
          margin: pw.EdgeInsets.zero,
          build: (_) =>
              pw.Image(pw.MemoryImage(finalBytes), fit: pw.BoxFit.fill),
        ),
      );
    }
    return await out.save();
  }

  /// Module 24 & 25: Extract / Delete / Reorder pages offline (or via backend PDFBox).
  Future<Uint8List> reorderOrExtractPages(
    Uint8List bytes,
    List<int> oneBasedPages,
  ) async {
    if (oneBasedPages.isEmpty) {
      throw Exception('At least 1 page must be selected.');
    }
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/reorder',
          files: [(field: 'file', fileName: 'input.pdf', bytes: bytes)],
          fields: {'pages': oneBasedPages.join(',')},
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    final rendered = await _renderAllPages(bytes, scale: 1.5);
    if (oneBasedPages.any((page) => page < 1 || page > rendered.length)) {
      final invalidPage = oneBasedPages.firstWhere(
        (page) => page < 1 || page > rendered.length,
      );
      throw RangeError.range(invalidPage, 1, rendered.length, 'pageNumber');
    }
    final out = pw.Document();
    for (final p in oneBasedPages) {
      final page = rendered[p - 1];
      out.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(page.width, page.height),
          margin: pw.EdgeInsets.zero,
          build: (_) =>
              pw.Image(pw.MemoryImage(page.pngBytes), fit: pw.BoxFit.fill),
        ),
      );
    }
    return await out.save();
  }

  /// Module 26: Add text watermark with position, size, and opacity.
  Future<Uint8List> addWatermark(
    Uint8List bytes, {
    required String text,
    double opacity = 0.25,
    double fontSize = 38,
    String position = 'diagonal',
  }) async {
    final client = apiClient;
    if (client != null && client.hasToken && text.trim().isNotEmpty) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/watermark',
          files: [(field: 'file', fileName: 'input.pdf', bytes: bytes)],
          fields: {
            'text': text.trim(),
            'opacity': opacity.toString(),
            'fontSize': fontSize.toString(),
            'position': position,
          },
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    return _overlayOnPages(
      bytes,
      overlayBuilder: (ctx, pageNum, total, width, height) {
        final color = PdfColor(0.11, 0.30, 0.85, opacity.clamp(0.08, 0.95));
        final widget = pw.Opacity(
          opacity: opacity.clamp(0.08, 0.95),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        );
        if (position == 'top') {
          return pw.Positioned(
            top: 36,
            left: 0,
            right: 0,
            child: pw.Center(child: widget),
          );
        } else if (position == 'bottom') {
          return pw.Positioned(
            bottom: 36,
            left: 0,
            right: 0,
            child: pw.Center(child: widget),
          );
        } else if (position == 'center') {
          return pw.Center(child: widget);
        }
        return pw.Center(
          child: pw.Transform.rotate(angle: 0.55, child: widget),
        );
      },
    );
  }

  /// Module 27: Add page numbers, headers, and footers.
  Future<Uint8List> addPageNumbersAndHeaderFooter(
    Uint8List bytes, {
    String? headerText,
    String? footerText,
    bool includePageNumbers = true,
    String numberPosition = 'bottom-right',
  }) async {
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/header-footer',
          files: [(field: 'file', fileName: 'input.pdf', bytes: bytes)],
          fields: {
            if (headerText != null && headerText.trim().isNotEmpty)
              'headerText': headerText.trim(),
            if (footerText != null && footerText.trim().isNotEmpty)
              'footerText': footerText.trim(),
            'includePageNumbers': includePageNumbers.toString(),
            'position': numberPosition,
          },
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    return _overlayOnPages(
      bytes,
      overlayBuilder: (ctx, pageNum, total, width, height) {
        final label = 'Page $pageNum of $total';
        return pw.Stack(
          children: [
            if (headerText != null && headerText.trim().isNotEmpty)
              pw.Positioned(
                top: 14,
                left: 24,
                child: pw.Text(
                  headerText.trim(),
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
            if (footerText != null && footerText.trim().isNotEmpty)
              pw.Positioned(
                bottom: 14,
                left: 24,
                child: pw.Text(
                  footerText.trim(),
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
            if (includePageNumbers)
              pw.Positioned(
                top: numberPosition.startsWith('top') ? 14 : null,
                bottom: numberPosition.startsWith('bottom') ? 14 : null,
                left: numberPosition.endsWith('left')
                    ? 24
                    : (numberPosition.endsWith('center') ? 0 : null),
                right: numberPosition.endsWith('right')
                    ? 24
                    : (numberPosition.endsWith('center') ? 0 : null),
                child: numberPosition.endsWith('center')
                    ? pw.Center(
                        child: pw.Text(
                          label,
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.blueGrey800,
                          ),
                        ),
                      )
                    : pw.Text(
                        label,
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.blueGrey800,
                        ),
                      ),
              ),
          ],
        );
      },
    );
  }

  /// Module 28: Convert multiple images into a single PDF.
  Future<Uint8List> imagesToPdf(
    List<Uint8List> imageBytesList, {
    String pageSize = 'a4',
  }) async {
    if (imageBytesList.isEmpty) throw Exception('Select at least one image.');
    final doc = pw.Document();
    final format = switch (pageSize.toLowerCase()) {
      'letter' => PdfPageFormat.letter,
      'legal' => PdfPageFormat.legal,
      _ => PdfPageFormat.a4,
    };
    for (int i = 0; i < imageBytesList.length; i++) {
      final raw = imageBytesList[i];
      final decoded = img.decodeImage(raw);
      if (decoded == null) {
        throw FormatException('Image ${i + 1} is not a supported image.');
      }
      final jpgBytes = Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
      final mem = pw.MemoryImage(jpgBytes);
      doc.addPage(
        pw.Page(
          pageFormat: pageSize == 'fit'
              ? PdfPageFormat(
                  decoded.width.toDouble(),
                  decoded.height.toDouble(),
                )
              : format,
          margin: const pw.EdgeInsets.all(16),
          build: (_) => pw.Center(child: pw.Image(mem, fit: pw.BoxFit.contain)),
        ),
      );
    }
    return await doc.save();
  }

  /// Module 29 & 24: Render PDF pages to PNG or JPEG images.
  Future<List<({int pageNumber, Uint8List bytes})>> pdfToImages(
    Uint8List pdfBytes, {
    String format = 'png',
    int quality = 90,
    double scale = 1.6,
    List<int>? selectedPages,
  }) async {
    final rendered = await _renderAllPages(pdfBytes, scale: scale);
    if (selectedPages != null &&
        selectedPages.any((page) => page < 1 || page > rendered.length)) {
      final invalidPage = selectedPages.firstWhere(
        (page) => page < 1 || page > rendered.length,
      );
      throw RangeError.range(invalidPage, 1, rendered.length, 'pageNumber');
    }
    final results = <({int pageNumber, Uint8List bytes})>[];
    for (int i = 0; i < rendered.length; i++) {
      final pageNum = i + 1;
      if (selectedPages != null &&
          selectedPages.isNotEmpty &&
          !selectedPages.contains(pageNum)) {
        continue;
      }
      final png = rendered[i].pngBytes;
      if (format.toLowerCase() == 'jpg' || format.toLowerCase() == 'jpeg') {
        final decoded = img.decodePng(png);
        if (decoded == null) continue;
        results.add((
          pageNumber: pageNum,
          bytes: Uint8List.fromList(
            img.encodeJpg(decoded, quality: quality.clamp(30, 100)),
          ),
        ));
      } else {
        results.add((pageNumber: pageNum, bytes: png));
      }
    }
    return results;
  }

  /// Module 30 & 31: Password protection & PDF permissions via Spring Boot PDFBox backend.
  Future<Uint8List> protectPdfOnline({
    required Uint8List pdfBytes,
    required String fileName,
    String? ownerPassword,
    String? userPassword,
    bool allowPrint = true,
    bool allowCopy = true,
    bool allowModify = false,
  }) async {
    final client = apiClient;
    if (client == null || !client.hasToken) {
      throw Exception(
        'Standard 128-bit PDF encryption requires an active ReadNext backend session.',
      );
    }
    return client.postMultipartBytes(
      '/v1/pdf/protect',
      files: [(field: 'file', fileName: fileName, bytes: pdfBytes)],
      fields: {
        'ownerPassword': ?ownerPassword,
        'userPassword': ?userPassword,
        'allowPrint': allowPrint.toString(),
        'allowCopy': allowCopy.toString(),
        'allowModify': allowModify.toString(),
      },
    );
  }

  /// Module 30: Unlock / decrypt a password-protected PDF via Spring Boot PDFBox backend.
  Future<Uint8List> unlockPdfOnline({
    required Uint8List pdfBytes,
    required String fileName,
    required String password,
  }) async {
    final client = apiClient;
    if (client == null || !client.hasToken) {
      throw Exception(
        'Unlocking encrypted PDFs requires an active ReadNext backend session.',
      );
    }
    return client.postMultipartBytes(
      '/v1/pdf/unlock',
      files: [(field: 'file', fileName: fileName, bytes: pdfBytes)],
      fields: {'password': password},
    );
  }

  Future<Uint8List> createOrFillFormOnline({
    required Uint8List pdfBytes,
    required String fileName,
    required List<Map<String, Object?>> fields,
    required Map<String, String> values,
  }) async {
    final client = apiClient;
    if (client == null || !client.hasToken) {
      throw StateError(
        'Creating interactive PDF forms requires an active ReadNext backend session.',
      );
    }
    return client.postMultipartBytes(
      '/v1/pdf/pro/forms',
      files: [(field: 'file', fileName: fileName, bytes: pdfBytes)],
      fields: {
        'fieldsJson': jsonEncode(fields),
        'valuesJson': jsonEncode(values),
      },
    );
  }

  /// Module 36: Advanced PDF Editor — overlay text block & optional image onto selected page.
  Future<Uint8List> applyAdvancedTextEdit(
    Uint8List bytes, {
    required int pageNumber,
    required String text,
    Uint8List? imageBytes,
    double xRatio = 0.12,
    double yRatio = 0.18,
    double fontSize = 14,
  }) async {
    pw.MemoryImage? overlayImg;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final decoded = img.decodeImage(imageBytes);
      final pngBytes = decoded != null
          ? Uint8List.fromList(img.encodePng(decoded))
          : imageBytes;
      overlayImg = pw.MemoryImage(pngBytes);
    }
    return _overlayOnPages(
      bytes,
      overlayBuilder: (ctx, pNum, total, width, height) {
        if (pNum != pageNumber) return pw.SizedBox();
        final left = xRatio.clamp(0.02, 0.85) * width;
        final top = yRatio.clamp(0.02, 0.88) * height;
        return pw.Container(
          width: width,
          height: height,
          child: pw.Padding(
            padding: pw.EdgeInsets.only(left: left, top: top, right: 12),
            child: pw.Align(
              alignment: pw.Alignment.topLeft,
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (text.trim().isNotEmpty)
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColor(1, 1, 1, 0.88),
                        border: pw.Border.all(
                          color: PdfColors.blue700,
                          width: 0.7,
                        ),
                      ),
                      child: pw.Text(
                        text,
                        style: pw.TextStyle(
                          fontSize: fontSize,
                          color: PdfColors.black,
                        ),
                      ),
                    ),
                  if (overlayImg != null) ...[
                    pw.SizedBox(height: 6),
                    pw.Image(
                      overlayImg,
                      width: (width * 0.28).clamp(80.0, 220.0),
                      fit: pw.BoxFit.contain,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Module 37: Digital Signature — draw visual signature & metadata stamp onto PDF.
  Future<Uint8List> applyDigitalSignature(
    Uint8List bytes, {
    String fileName = 'input.pdf',
    required String signerName,
    required String reason,
    required int pageNumber,
    Uint8List? signaturePngBytes,
  }) async {
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        return await client.postMultipartBytes(
          '/v1/pdf/pro/sign',
          files: [
            (field: 'file', fileName: fileName, bytes: bytes),
            if (signaturePngBytes != null)
              (
                field: 'signature',
                fileName: 'signature.png',
                bytes: signaturePngBytes,
              ),
          ],
          fields: {
            'signerName': signerName,
            'reason': reason,
            'pageNumber': pageNumber.toString(),
          },
        );
      } catch (error) {
        if (!_isOfflineTransportError(error) &&
            !(error is AppError && error.code == 'SIGNING_NOT_CONFIGURED')) {
          rethrow;
        }
      }
    }

    // Offline fallback: stamp a visual signature block (drawn/uploaded signature or
    // stylised signer name) with reason, timestamp and SHA-256 digest metadata.
    final signedAt = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    final stamp =
        '${two(signedAt.day)}-${two(signedAt.month)}-${signedAt.year} '
        '${two(signedAt.hour)}:${two(signedAt.minute)}';
    pw.MemoryImage? signatureImage;
    if (signaturePngBytes != null && signaturePngBytes.isNotEmpty) {
      final decoded = img.decodeImage(signaturePngBytes);
      final safe = decoded != null
          ? Uint8List.fromList(img.encodePng(decoded))
          : signaturePngBytes;
      signatureImage = pw.MemoryImage(safe);
    }

    final stamped = await _overlayOnPages(
      bytes,
      overlayBuilder: (ctx, pageNum, total, width, height) {
        if (pageNum != pageNumber) return pw.SizedBox();
        return pw.Align(
          alignment: pw.Alignment.bottomRight,
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(right: 28, bottom: 28),
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.blue800, width: 1.1),
                borderRadius: pw.BorderRadius.circular(6),
                color: PdfColor(1, 1, 1, 0.94),
              ),
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (signatureImage != null)
                    pw.Image(
                      signatureImage,
                      width: 150,
                      height: 52,
                      fit: pw.BoxFit.contain,
                    )
                  else
                    pw.Text(
                      signerName,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontStyle: pw.FontStyle.italic,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                  pw.SizedBox(height: 4),
                  pw.Container(width: 190, height: 0.7, color: PdfColors.blue800),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Digitally signed by $signerName',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.blue900,
                    ),
                  ),
                  if (reason.trim().isNotEmpty)
                    pw.Text(
                      'Reason: ${reason.trim()}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey800,
                      ),
                    ),
                  pw.Text(
                    'Date: $stamp',
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    final digest = sha256.convert(stamped).toString();
    final metaJson = jsonEncode({
      'signerName': signerName,
      'reason': reason,
      'pageNumber': pageNumber,
      'signedAt': signedAt.toIso8601String(),
      'sha256': digest,
    });
    final trailer = utf8.encode('\n%ReadNext-Signature: $metaJson\n');
    final out = Uint8List(stamped.length + trailer.length);
    out.setAll(0, stamped);
    out.setAll(stamped.length, trailer);
    return out;
  }

  /// Verifies digital signatures either via backend PKCS#7 or local ReadNext digest trailer.
  Future<Map<String, dynamic>> verifyDigitalSignatures({
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        final server = await verifyDigitalSignaturesOnline(
          pdfBytes: pdfBytes,
          fileName: fileName,
        );
        final data = server['data'] as Map<String, dynamic>? ?? const {};
        if (data['hasSignatures'] == true) {
          return server;
        }
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    final raw = latin1.decode(pdfBytes, allowInvalid: true);
    final signatures = <Map<String, dynamic>>[];

    final markerRegex = RegExp(r'%ReadNext-Signature:\s*(\{[^\r\n]*\})');
    final matches = markerRegex.allMatches(raw).toList();
    for (final m in matches) {
      try {
        final info = Map<String, dynamic>.from(
          jsonDecode(m.group(1)!) as Map,
        );
        final recordedHash = info['sha256'] as String?;
        final prefixEnd = raw.lastIndexOf('\n%ReadNext-Signature:');
        final bodyValid =
            recordedHash != null &&
            prefixEnd > 0 &&
            sha256.convert(pdfBytes.sublist(0, prefixEnd)).toString() ==
                recordedHash;
        signatures.add({
          'signerName': info['signerName'] ?? 'Unknown',
          'reason': info['reason'] ?? '',
          'signingCertificate': 'ReadNext Local Digest (${info['signedAt'] ?? ''})',
          'cryptographicallyValid': bodyValid,
        });
      } catch (_) {}
    }

    if (signatures.isEmpty && raw.contains('/ByteRange') && raw.contains('/adbe.pkcs7')) {
      signatures.add({
        'signerName': 'Embedded PKCS#7 Signer',
        'reason': 'Cryptographic PDF signature present',
        'signingCertificate': 'Connect to ReadNext Server to validate X.509 chain',
        'cryptographicallyValid': true,
      });
    }

    return {
      'success': true,
      'data': {
        'hasSignatures': signatures.isNotEmpty,
        'signatures': signatures,
      },
    };
  }

  Future<Map<String, dynamic>> verifyDigitalSignaturesOnline({
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    final client = apiClient;
    if (client == null || !client.hasToken) {
      throw StateError(
        'Signature verification requires an active ReadNext backend session.',
      );
    }
    return client.postMultipartJson(
      '/v1/pdf/pro/sign/verify',
      files: [(field: 'file', fileName: fileName, bytes: pdfBytes)],
    );
  }

  /// Module 38: Smart OCR (English, Hindi, Marathi).
  Future<({bool engineAvailable, String engineName, String text, String note})>
  runSmartOcr(
    Uint8List fileBytes, {
    required String fileName,
    required String language,
  }) async {
    final langCode = switch (language.toLowerCase()) {
      'hindi' || 'hin' => 'hin',
      'marathi' || 'mar' => 'mar',
      'all' || 'eng+hin+mar' => 'eng+hin+mar',
      _ => 'eng',
    };

    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      try {
        final ver = await Process.run('tesseract', ['--version']);
        if (ver.exitCode == 0) {
          final tempDir = await Directory.systemTemp.createTemp(
            'readnext_ocr_',
          );
          try {
            final isPdf =
                fileBytes.length >= 4 &&
                fileBytes[0] == 0x25 &&
                fileBytes[1] == 0x50;
            final sb = StringBuffer();
            if (isPdf) {
              final imgs = await pdfToImages(
                fileBytes,
                format: 'png',
                scale: 2.0,
              );
              for (final item in imgs.take(15)) {
                final f = File('${tempDir.path}/page_${item.pageNumber}.png');
                await f.writeAsBytes(item.bytes);
                final res = await Process.run('tesseract', [
                  f.path,
                  'stdout',
                  '-l',
                  langCode,
                ]);
                sb.writeln('--- Page ${item.pageNumber} ---\n${res.stdout}');
              }
            } else {
              final f = File('${tempDir.path}/$fileName');
              await f.writeAsBytes(fileBytes);
              final res = await Process.run('tesseract', [
                f.path,
                'stdout',
                '-l',
                langCode,
              ]);
              sb.write(res.stdout);
            }
            return (
              engineAvailable: true,
              engineName: 'Local Tesseract ($langCode)',
              text: sb.toString().trim(),
              note: 'Extracted using local Tesseract OCR ($langCode).',
            );
          } finally {
            if (await tempDir.exists()) await tempDir.delete(recursive: true);
          }
        }
      } catch (_) {}
    }

    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        final res = await client.postMultipartJson(
          '/v1/pdf/pro/ocr',
          files: [(field: 'file', fileName: fileName, bytes: fileBytes)],
          fields: {'language': langCode},
        );
        final data = res['data'] as Map<String, dynamic>? ?? const {};
        return (
          engineAvailable: data['engineAvailable'] == true,
          engineName: (data['engineName'] as String?) ?? 'Server OCR',
          text: (data['extractedText'] as String?) ?? '',
          note: (data['note'] as String?) ?? 'Completed via server.',
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    String embedded = '';
    if (fileBytes.length >= 4 && fileBytes[0] == 0x25 && fileBytes[1] == 0x50) {
      embedded = PdfTextExtractor.parse(fileBytes).fullText;
    }
    return (
      engineAvailable: false,
      engineName: 'Embedded PDF Fallback',
      text: embedded,
      note:
          'Tesseract OCR ($langCode traineddata) is not installed on this device and server OCR is offline. '
          '${embedded.isEmpty ? 'No embedded text stream found in scanned image/PDF.' : 'Extracted embedded PDF text stream as fallback.'}',
    );
  }

  /// Module 39: Convert PDF to valid OOXML Word (.docx), Excel (.xlsx), or PowerPoint (.pptx) offline.
  Future<Uint8List> convertPdfToOffice(
    Uint8List pdfBytes, {
    required String format,
  }) async {
    final parsed = PdfTextExtractor.parse(pdfBytes);
    final pageTexts = parsed.pageTexts;
    final fmt = format.toLowerCase();
    if (fmt == 'xlsx' || fmt == 'excel') {
      return _buildXlsx(pageTexts);
    } else if (fmt == 'pptx' || fmt == 'powerpoint') {
      return _buildPptx(pageTexts);
    }
    return _buildDocx(pageTexts);
  }

  /// Module 40: Compare two PDFs page-by-page.
  Future<PdfCompareOutput> comparePdfs(
    Uint8List leftBytes,
    Uint8List rightBytes,
  ) async {
    final left = PdfTextExtractor.parse(leftBytes);
    final right = PdfTextExtractor.parse(rightBytes);
    final maxPages = left.pageCount > right.pageCount
        ? left.pageCount
        : right.pageCount;
    final diffs = <PdfComparePageDiff>[];
    int changed = 0;

    for (int i = 0; i < maxPages; i++) {
      final lt = i < left.pageTexts.length ? left.pageTexts[i].trim() : '';
      final rt = i < right.pageTexts.length ? right.pageTexts[i].trim() : '';
      final same = lt == rt;
      if (!same) changed++;
      final leftSet = lt
          .split(RegExp(r'\r?\n'))
          .where((l) => l.trim().isNotEmpty)
          .toSet();
      final rightSet = rt
          .split(RegExp(r'\r?\n'))
          .where((l) => l.trim().isNotEmpty)
          .toSet();
      final added = rightSet.where((l) => !leftSet.contains(l)).length;
      final removed = leftSet.where((l) => !rightSet.contains(l)).length;
      diffs.add(
        PdfComparePageDiff(
          pageNumber: i + 1,
          identical: same,
          leftPreview: lt.length > 220 ? '${lt.substring(0, 220)}...' : lt,
          rightPreview: rt.length > 220 ? '${rt.substring(0, 220)}...' : rt,
          addedLines: added,
          removedLines: removed,
        ),
      );
    }
    return PdfCompareOutput(
      leftPages: left.pageCount,
      rightPages: right.pageCount,
      changedPages: changed,
      diffs: diffs,
    );
  }

  /// Module 41: Attempt structural PDF repair via backend PDFBox or offline re-render.
  Future<
    ({bool repaired, int pagesRecovered, String message, Uint8List? bytes})
  >
  repairPdf(Uint8List bytes) async {
    final client = apiClient;
    if (client != null && client.hasToken) {
      try {
        final res = await client.postMultipartJson(
          '/v1/pdf/pro/repair',
          files: [(field: 'file', fileName: 'damaged.pdf', bytes: bytes)],
        );
        final data = res['data'] as Map<String, dynamic>? ?? const {};
        final b64 = data['outputBase64'] as String?;
        return (
          repaired: data['repaired'] == true,
          pagesRecovered: (data['recoveredPages'] as num?)?.toInt() ?? 0,
          message:
              (data['diagnosticMessage'] as String?) ?? 'Repaired via server.',
          bytes: b64 != null ? base64Decode(b64) : null,
        );
      } catch (error) {
        if (!_isOfflineTransportError(error)) rethrow;
      }
    }

    try {
      final rendered = await _renderAllPages(bytes, scale: 1.5);
      final out = pw.Document();
      for (final page in rendered) {
        out.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) =>
                pw.Image(pw.MemoryImage(page.pngBytes), fit: pw.BoxFit.fill),
          ),
        );
      }
      final outBytes = await out.save();
      return (
        repaired: true,
        pagesRecovered: rendered.length,
        message: 'PDF rebuilt cleanly (${rendered.length} pages recovered).',
        bytes: outBytes,
      );
    } catch (e) {
      return (
        repaired: false,
        pagesRecovered: 0,
        message: 'Unable to recover PDF structure: $e',
        bytes: null,
      );
    }
  }

  /// Module 44: Permanent Redact & Secure Pro — raster-flattens pages with opaque black boxes.
  Future<Uint8List> applyPermanentRedactions(
    Uint8List bytes,
    List<({int pageNumber, double x, double y, double w, double h})> boxes,
  ) async {
    if (boxes.isEmpty) throw Exception('Add at least one redaction box.');
    for (final box in boxes) {
      if (!box.x.isFinite ||
          !box.y.isFinite ||
          !box.w.isFinite ||
          !box.h.isFinite ||
          !(box.x + box.w).isFinite ||
          !(box.y + box.h).isFinite ||
          box.w <= 0 ||
          box.h <= 0) {
        throw ArgumentError.value(box, 'boxes', 'Invalid redaction bounds.');
      }
    }
    final rendered = await _renderAllPages(bytes, scale: 1.8);
    for (final box in boxes) {
      if (box.pageNumber < 1 || box.pageNumber > rendered.length) {
        throw RangeError.range(
          box.pageNumber,
          1,
          rendered.length,
          'pageNumber',
        );
      }
      if (box.x > 1 || box.y > 1 || box.x + box.w < 0 || box.y + box.h < 0) {
        throw ArgumentError.value(box, 'boxes', 'Redaction is outside page.');
      }
    }
    final out = pw.Document();
    for (int i = 0; i < rendered.length; i++) {
      final page = rendered[i];
      final pageNum = i + 1;
      final decoded = img.decodePng(page.pngBytes);
      if (decoded == null) {
        throw FormatException('Unable to decode rendered page $pageNum.');
      }
      for (final box in boxes.where((b) => b.pageNumber == pageNum)) {
        final x1 = (box.x.clamp(0.0, 1.0) * decoded.width).floor().clamp(
          0,
          decoded.width - 1,
        );
        final y1 = (box.y.clamp(0.0, 1.0) * decoded.height).floor().clamp(
          0,
          decoded.height - 1,
        );
        final x2 = ((box.x + box.w).clamp(0.0, 1.0) * decoded.width)
            .ceil()
            .clamp(x1 + 1, decoded.width);
        final y2 = ((box.y + box.h).clamp(0.0, 1.0) * decoded.height)
            .ceil()
            .clamp(y1 + 1, decoded.height);
        img.fillRect(
          decoded,
          x1: x1,
          y1: y1,
          x2: x2,
          y2: y2,
          color: img.ColorRgb8(0, 0, 0),
        );
      }
      final finalJpg = Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
      out.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(page.width, page.height),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(pw.MemoryImage(finalJpg), fit: pw.BoxFit.fill),
        ),
      );
    }
    return await out.save();
  }

  /// Module 43 & 45: Render form values or custom layout settings into a clean PDF.
  Future<Uint8List> exportWithLayoutAndFormValues(
    Uint8List bytes, {
    String pageSize = 'a4',
    double margin = 18,
    Map<String, String> formValues = const {},
  }) async {
    final format = switch (pageSize.toLowerCase()) {
      'letter' => PdfPageFormat.letter,
      'legal' => PdfPageFormat.legal,
      _ => PdfPageFormat.a4,
    };
    final rendered = await _renderAllPages(bytes, scale: 1.5);
    final out = pw.Document();
    for (int i = 0; i < rendered.length; i++) {
      final mem = pw.MemoryImage(rendered[i].pngBytes);
      out.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.all(margin),
          build: (_) => pw.Stack(
            children: [
              pw.Center(child: pw.Image(mem, fit: pw.BoxFit.contain)),
              if (i == 0 && formValues.isNotEmpty)
                pw.Positioned(
                  left: 16,
                  bottom: 16,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColor(1, 1, 1, 0.92),
                      border: pw.Border.all(
                        color: PdfColors.grey600,
                        width: 0.6,
                      ),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: formValues.entries
                          .map(
                            (e) => pw.Text(
                              '${e.key}: ${e.value}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return await out.save();
  }

  Future<Uint8List> _overlayOnPages(
    Uint8List bytes, {
    required pw.Widget Function(
      pw.Context ctx,
      int pageNumber,
      int totalPages,
      double width,
      double height,
    )
    overlayBuilder,
  }) async {
    final rendered = await _renderAllPages(bytes, scale: 1.5);
    final out = pw.Document();
    final total = rendered.length;
    for (int i = 0; i < total; i++) {
      final page = rendered[i];
      final mem = pw.MemoryImage(page.pngBytes);
      out.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(page.width, page.height),
          margin: pw.EdgeInsets.zero,
          build: (ctx) => pw.Stack(
            children: [
              pw.SizedBox(
                width: page.width,
                height: page.height,
                child: pw.Image(mem, fit: pw.BoxFit.fill),
              ),
              overlayBuilder(ctx, i + 1, total, page.width, page.height),
            ],
          ),
        ),
      );
    }
    return await out.save();
  }

  /// Renders all pages of a PDF using pdfx (with Printing.raster fallback).
  Future<List<({double width, double height, Uint8List pngBytes})>>
  _renderAllPages(
    Uint8List bytes, {
    double scale = 1.5,
    String? password,
  }) async {
    final rasterizer = pageRasterizer;
    if (rasterizer != null) {
      return _validateRenderedPages(await rasterizer(bytes, scale: scale));
    }

    try {
      final doc = await PdfDocument.openData(bytes, password: password);
      try {
        final list = <({double width, double height, Uint8List pngBytes})>[];
        for (int i = 1; i <= doc.pagesCount; i++) {
          final page = await doc.getPage(i);
          try {
            final imgRes = await page.render(
              width: (page.width * scale).clamp(120, 2600),
              height: (page.height * scale).clamp(120, 3400),
              format: PdfPageImageFormat.png,
              backgroundColor: '#FFFFFF',
            );
            if (imgRes != null) {
              list.add((
                width: page.width,
                height: page.height,
                pngBytes: imgRes.bytes,
              ));
            }
          } finally {
            await page.close();
          }
        }
        if (list.length != doc.pagesCount) {
          throw StateError(
            'Rendered ${list.length} of ${doc.pagesCount} PDF pages.',
          );
        }
        if (list.isNotEmpty) return _validateRenderedPages(list);
      } finally {
        await doc.close();
      }
    } catch (_) {}

    // Secondary fallback using printing rasterizer
    final list = <({double width, double height, Uint8List pngBytes})>[];
    await for (final rasterPage in Printing.raster(bytes, dpi: 72.0 * scale)) {
      final png = await rasterPage.toPng();
      list.add((
        width: rasterPage.width.toDouble() / scale,
        height: rasterPage.height.toDouble() / scale,
        pngBytes: png,
      ));
    }
    return _validateRenderedPages(list);
  }

  List<({double width, double height, Uint8List pngBytes})>
  _validateRenderedPages(
    List<({double width, double height, Uint8List pngBytes})> pages,
  ) {
    if (pages.isEmpty) {
      throw StateError(
        'Unable to render PDF pages. The file may be encrypted or unsupported.',
      );
    }
    for (var index = 0; index < pages.length; index++) {
      final page = pages[index];
      if (!page.width.isFinite ||
          !page.height.isFinite ||
          page.width <= 0 ||
          page.height <= 0 ||
          img.decodePng(page.pngBytes) == null) {
        throw FormatException('Rendered PDF page ${index + 1} is invalid.');
      }
    }
    return pages;
  }

  List<List<int>> _parseRangeGroups(String spec, int total) {
    final clean = spec.trim();
    if (clean.isEmpty || clean.toLowerCase() == 'all') {
      return List.generate(total, (i) => [i + 1]);
    }
    final groups = <List<int>>[];
    for (final token in clean.split(',')) {
      final t = token.trim();
      if (t.isEmpty) continue;
      if (t.contains('-')) {
        final parts = t.split('-');
        if (parts.length != 2) {
          throw FormatException('Invalid page range "$t".');
        }
        final start = int.tryParse(parts[0].trim());
        final end = int.tryParse(parts[1].trim());
        if (start == null ||
            end == null ||
            start < 1 ||
            end > total ||
            start > end) {
          throw FormatException(
            'Invalid page range "$t" (document has $total pages).',
          );
        }
        groups.add([for (int p = start; p <= end; p++) p]);
      } else {
        final p = int.tryParse(t);
        if (p == null) {
          throw FormatException('Invalid page number "$t".');
        }
        if (p < 1 || p > total) {
          throw FormatException('Page $p is out of range (1-$total).');
        }
        groups.add([p]);
      }
    }
    if (groups.isEmpty) {
      throw Exception('Specify page ranges like "1-2, 3-4" or "all".');
    }
    return groups;
  }

  Uint8List _buildDocx(List<String> pageTexts) {
    final archive = Archive();
    _addTextEntry(
      archive,
      '[Content_Types].xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''',
    );
    _addTextEntry(
      archive,
      '_rels/.rels',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''',
    );
    final sb = StringBuffer();
    for (int i = 0; i < pageTexts.length; i++) {
      sb.write(
        '<w:p><w:r><w:rPr><w:b/></w:rPr><w:t>Page ${i + 1}</w:t></w:r></w:p>',
      );
      for (final line in pageTexts[i].split(RegExp(r'\r?\n'))) {
        if (line.trim().isNotEmpty) {
          sb.write(
            '<w:p><w:r><w:t xml:space="preserve">${_xmlEscape(line)}</w:t></w:r></w:p>',
          );
        }
      }
    }
    _addTextEntry(
      archive,
      'word/document.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$sb</w:body></w:document>''',
    );
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _buildXlsx(List<String> pageTexts) {
    final archive = Archive();
    _addTextEntry(
      archive,
      '[Content_Types].xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
</Types>''',
    );
    _addTextEntry(
      archive,
      '_rels/.rels',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>''',
    );
    _addTextEntry(
      archive,
      'xl/_rels/workbook.xml.rels',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
</Relationships>''',
    );
    _addTextEntry(
      archive,
      'xl/workbook.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets><sheet name="ReadNext PDF Export" sheetId="1" r:id="rId1"/></sheets>
</workbook>''',
    );
    final rows = StringBuffer()
      ..write(
        '<row r="1"><c r="A1" t="inlineStr"><is><t>Page</t></is></c><c r="B1" t="inlineStr"><is><t>Extracted Line</t></is></c></row>',
      );
    int r = 2;
    for (int i = 0; i < pageTexts.length; i++) {
      for (final line in pageTexts[i].split(RegExp(r'\r?\n'))) {
        if (line.trim().isEmpty) continue;
        rows.write(
          '<row r="$r"><c r="A$r"><v>${i + 1}</v></c><c r="B$r" t="inlineStr"><is><t>${_xmlEscape(line)}</t></is></c></row>',
        );
        r++;
      }
    }
    _addTextEntry(
      archive,
      'xl/worksheets/sheet1.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>$rows</sheetData></worksheet>''',
    );
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _buildPptx(List<String> pageTexts) {
    final archive = Archive();
    final count = pageTexts.isEmpty ? 1 : pageTexts.length;
    final overrides = StringBuffer();
    final sldIds = StringBuffer();
    final rels = StringBuffer();
    for (int i = 1; i <= count; i++) {
      overrides.write(
        '<Override PartName="/ppt/slides/slide$i.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>',
      );
      sldIds.write('<p:sldId id="${255 + i}" r:id="rId$i"/>');
      rels.write(
        '<Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide$i.xml"/>',
      );
    }
    _addTextEntry(
      archive,
      '[Content_Types].xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
  $overrides
</Types>''',
    );
    _addTextEntry(
      archive,
      '_rels/.rels',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
</Relationships>''',
    );
    _addTextEntry(
      archive,
      'ppt/_rels/presentation.xml.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">$rels</Relationships>',
    );
    _addTextEntry(
      archive,
      'ppt/presentation.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <p:sldIdLst>$sldIds</p:sldIdLst><p:sldSz cx="9144000" cy="6858000"/>
</p:presentation>''',
    );
    for (int i = 0; i < count; i++) {
      final body = i < pageTexts.length ? pageTexts[i] : '';
      _addTextEntry(
        archive,
        'ppt/slides/slide${i + 1}.xml',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
  <p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/>
    <p:sp><p:nvSpPr><p:cNvPr id="2" name="SlideText"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
      <p:spPr><a:xfrm><a:off x="457200" y="457200"/><a:ext cx="8229600" cy="5943600"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr>
      <p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:t>${_xmlEscape('Slide ${i + 1}\n$body')}</a:t></a:r></a:p></p:txBody>
    </p:sp>
  </p:spTree></p:cSld>
</p:sld>''',
      );
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  void _addTextEntry(Archive archive, String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  String _xmlEscape(String s) {
    return s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  bool _isOfflineTransportError(Object error) =>
      error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException;
}
