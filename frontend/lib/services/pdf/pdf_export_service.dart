import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img_pkg;
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pfx;
import '../../core/services/pdf_text_extractor.dart';
import '../../data/models/annotation_model.dart';
import '../file_service.dart';

class PdfExportService {
  static void verifyPdfBytes(Uint8List bytes, {int? expectedMinPages}) {
    if (bytes.length < 16) {
      throw const FormatException('Generated PDF data is empty or truncated.');
    }
    final headLimit = math.min(bytes.length, 1024);
    final header = latin1.decode(bytes.sublist(0, headLimit), allowInvalid: true);
    if (!header.contains('%PDF-')) {
      throw const FormatException('File does not contain a valid %PDF- header.');
    }
    if (expectedMinPages != null && expectedMinPages > 0) {
      final parsed = PdfTextExtractor.parse(bytes);
      if (parsed.pageCount > 0 && parsed.pageCount < expectedMinPages) {
        throw StateError(
          'Exported PDF page count mismatch (expected $expectedMinPages, got ${parsed.pageCount}).',
        );
      }
    }
  }

  static Future<Uint8List> exportAnnotatedPdf({
    required Uint8List originalBytes,
    required List<AnnotationModel> annotations,
    String? password,
  }) async {
    verifyPdfBytes(originalBytes);

    // When no vector/canvas annotations are present, preserve the original
    // PDF structure cleanly without lossy re-rasterization.
    if (annotations.isEmpty) {
      return Uint8List.fromList(originalBytes);
    }

    final pdfDocument = await pfx.PdfDocument.openData(
      originalBytes,
      password: password,
    );
    try {
      final totalPages = pdfDocument.pagesCount;
      if (totalPages < 1) {
        throw const FormatException('PDF document contains no pages to export.');
      }

      final renderScale = totalPages > 20 ? 1.5 : 2.0;
      final pwDoc = pw.Document();

      for (int pageNum = 1; pageNum <= totalPages; pageNum++) {
        final page = await pdfDocument.getPage(pageNum);
        final double pageWidth;
        final double pageHeight;
        pfx.PdfPageImage? pageImage;
        try {
          pageWidth = page.width;
          pageHeight = page.height;
          if (!pageWidth.isFinite ||
              !pageHeight.isFinite ||
              pageWidth <= 0 ||
              pageHeight <= 0) {
            throw StateError('Page $pageNum has invalid dimensions.');
          }
          double targetW = pageWidth * renderScale;
          double targetH = pageHeight * renderScale;
          const maxDim = 2400.0;
          if (targetW > maxDim || targetH > maxDim) {
            final ratio = targetW > targetH
                ? maxDim / targetW
                : maxDim / targetH;
            targetW *= ratio;
            targetH *= ratio;
          }
          targetW = targetW.clamp(64.0, maxDim).toDouble();
          targetH = targetH.clamp(64.0, maxDim).toDouble();

          pageImage = await page.render(
            width: targetW,
            height: targetH,
            format: pfx.PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
        } finally {
          await page.close();
        }

        if (pageImage == null || pageImage.bytes.isEmpty) {
          throw StateError('Failed to render page $pageNum for PDF export.');
        }

        Uint8List embeddedBytes = pageImage.bytes;
        final decoded = img_pkg.decodePng(pageImage.bytes);
        if (decoded != null) {
          final jpgBytes = Uint8List.fromList(
            img_pkg.encodeJpg(decoded, quality: 88),
          );
          if (jpgBytes.isNotEmpty) {
            embeddedBytes = jpgBytes;
          }
        }

        final pageAnnotations = annotations
            .where((a) => a.pageNumber == pageNum)
            .toList();
        final imageMemory = pw.MemoryImage(embeddedBytes);
        final format = pw_pdf.PdfPageFormat(pageWidth, pageHeight);

        pwDoc.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.zero,
            build: (context) {
              return pw.Stack(
                children: [
                  pw.FullPage(
                    ignoreMargins: true,
                    child: pw.Image(imageMemory, fit: pw.BoxFit.fill),
                  ),
                  ...pageAnnotations.map(
                    (anno) => _buildAnnotationWidget(anno, pageWidth, pageHeight),
                  ),
                ],
              );
            },
          ),
        );
      }

      final savedBytes = Uint8List.fromList(await pwDoc.save());
      verifyPdfBytes(savedBytes, expectedMinPages: totalPages);
      return savedBytes;
    } finally {
      await pdfDocument.close();
    }
  }

  static ({double left, double top, double width, double height, double right, double bottom})
  _normalizeRect(AnnotationModel anno, double pageWidth, double pageHeight) {
    final l = math.min(anno.rect.left, anno.rect.right).clamp(0.0, pageWidth);
    final r = math.max(anno.rect.left, anno.rect.right).clamp(0.0, pageWidth);
    final t = math.min(anno.rect.top, anno.rect.bottom).clamp(0.0, pageHeight);
    final b = math.max(anno.rect.top, anno.rect.bottom).clamp(0.0, pageHeight);
    return (
      left: l.toDouble(),
      top: t.toDouble(),
      width: (r - l).clamp(4.0, pageWidth).toDouble(),
      height: (b - t).clamp(4.0, pageHeight).toDouble(),
      right: r.toDouble(),
      bottom: b.toDouble(),
    );
  }

  static pw.Widget _buildAnnotationWidget(AnnotationModel anno, double pageWidth, double pageHeight) {
    final pdfColor = pw_pdf.PdfColor.fromInt(anno.color.toARGB32());
    final box = _normalizeRect(anno, pageWidth, pageHeight);
    switch (anno.type) {
      case AnnotationType.highlight:
        return pw.Positioned(
          left: box.left,
          top: box.top,
          child: pw.Opacity(
            opacity: anno.opacity.clamp(0.15, 0.85),
            child: pw.Container(
              width: box.width,
              height: box.height,
              color: pdfColor,
            ),
          ),
        );

      case AnnotationType.underline:
        return pw.Positioned(
          left: box.left,
          top: (box.bottom - anno.strokeWidth).clamp(0.0, pageHeight),
          child: pw.Container(
            width: box.width,
            height: anno.strokeWidth.clamp(1.0, 8.0),
            color: pdfColor,
          ),
        );

      case AnnotationType.strikethrough:
        return pw.Positioned(
          left: box.left,
          top: (box.top + (box.height / 2)).clamp(0.0, pageHeight),
          child: pw.Container(
            width: box.width,
            height: anno.strokeWidth.clamp(1.0, 8.0),
            color: pdfColor,
          ),
        );

      case AnnotationType.textBox:
      case AnnotationType.stickyNote:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.top,
          child: pw.Container(
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              color: anno.type == AnnotationType.stickyNote
                  ? pw_pdf.PdfColors.amber100
                  : pw_pdf.PdfColors.white,
              border: pw.Border.all(
                color: pdfColor,
                width: 1,
              ),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              anno.text,
              style: pw.TextStyle(
                fontSize: 10,
                color: anno.type == AnnotationType.stickyNote
                    ? pw_pdf.PdfColors.brown900
                    : pdfColor,
              ),
            ),
          ),
        );

      case AnnotationType.rectangle:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.top,
          child: pw.Container(
            width: anno.rect.width.abs().clamp(4.0, pageWidth),
            height: anno.rect.height.abs().clamp(4.0, pageHeight),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: pdfColor,
                width: anno.strokeWidth.clamp(1.0, 12.0),
              ),
            ),
          ),
        );

      case AnnotationType.circle:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.top,
          child: pw.Container(
            width: anno.rect.width.abs().clamp(4.0, pageWidth),
            height: anno.rect.height.abs().clamp(4.0, pageHeight),
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              border: pw.Border.all(
                color: pdfColor,
                width: anno.strokeWidth.clamp(1.0, 12.0),
              ),
            ),
          ),
        );

      case AnnotationType.ink:
      case AnnotationType.signature:
        if (anno.points.length >= 2) {
          return pw.Positioned(
            left: 0,
            top: 0,
            child: pw.CustomPaint(
              size: pw_pdf.PdfPoint(pageWidth, pageHeight),
              painter: (canvas, size) {
                canvas
                  ..setStrokeColor(pdfColor)
                  ..setLineWidth(anno.strokeWidth.clamp(1.0, 12.0));
                final pts = anno.points;
                canvas.moveTo(pts.first.x, pageHeight - pts.first.y);
                for (int i = 1; i < pts.length; i++) {
                  canvas.lineTo(pts[i].x, pageHeight - pts[i].y);
                }
                canvas.strokePath();
              },
            ),
          );
        }
        return pw.SizedBox();

      case AnnotationType.line:
      case AnnotationType.arrow:
        return pw.Positioned(
          left: 0,
          top: 0,
          child: pw.CustomPaint(
            size: pw_pdf.PdfPoint(pageWidth, pageHeight),
            painter: (canvas, size) {
              canvas
                ..setStrokeColor(pdfColor)
                ..setLineWidth(anno.strokeWidth.clamp(1.0, 12.0))
                ..drawLine(
                  anno.rect.left,
                  pageHeight - anno.rect.top,
                  anno.rect.right,
                  pageHeight - anno.rect.bottom,
                )
                ..strokePath();
            },
          ),
        );

      case AnnotationType.stamp:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.top,
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: pdfColor, width: 2),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              anno.text.isEmpty ? 'APPROVED' : anno.text,
              style: pw.TextStyle(
                color: pdfColor,
                fontWeight: pw.FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        );
    }
  }

  static Future<void> saveToDisk(Uint8List bytes, String targetPath) async {
    verifyPdfBytes(bytes);
    await FileService.writeVerifiedFile(bytes: bytes, targetPath: targetPath);
  }
}
