import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pfx;
import '../../data/models/annotation_model.dart';

class PdfExportService {
  static Future<Uint8List> exportAnnotatedPdf({
    required Uint8List originalBytes,
    required List<AnnotationModel> annotations,
  }) async {
    final pdfDocument = await pfx.PdfDocument.openData(originalBytes);
    final totalPages = pdfDocument.pagesCount;
    final pwDoc = pw.Document();

    for (int pageNum = 1; pageNum <= totalPages; pageNum++) {
      final page = await pdfDocument.getPage(pageNum);
      // High-res rendering for print & export quality
      final pageImage = await page.render(
        width: page.width * 2.0,
        height: page.height * 2.0,
        format: pfx.PdfPageImageFormat.png,
      );
      await page.close();

      final pageAnnotations = annotations.where((a) => a.pageNumber == pageNum).toList();

      if (pageImage != null) {
        final imageMemory = pw.MemoryImage(pageImage.bytes);
        final format = pw_pdf.PdfPageFormat(page.width, page.height);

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
                  // Render overlay annotations
                  ...pageAnnotations.map((anno) {
                    return _buildAnnotationWidget(anno, page.width, page.height);
                  }),
                ],
              );
            },
          ),
        );
      }
    }

    await pdfDocument.close();
    return await pwDoc.save();
  }

  static pw.Widget _buildAnnotationWidget(AnnotationModel anno, double pageWidth, double pageHeight) {
    final pdfColor = pw_pdf.PdfColor.fromInt(anno.color.toARGB32());
    switch (anno.type) {
      case AnnotationType.highlight:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.top,
          child: pw.Opacity(
            opacity: anno.opacity.clamp(0.15, 0.85),
            child: pw.Container(
              width: anno.rect.width.abs().clamp(4.0, pageWidth),
              height: anno.rect.height.abs().clamp(4.0, pageHeight),
              color: pdfColor,
            ),
          ),
        );

      case AnnotationType.underline:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.bottom - anno.strokeWidth,
          child: pw.Container(
            width: anno.rect.width.abs().clamp(4.0, pageWidth),
            height: anno.strokeWidth.clamp(1.0, 8.0),
            color: pdfColor,
          ),
        );

      case AnnotationType.strikethrough:
        return pw.Positioned(
          left: anno.rect.left,
          top: anno.rect.top + (anno.rect.height / 2),
          child: pw.Container(
            width: anno.rect.width.abs().clamp(4.0, pageWidth),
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
    final file = File(targetPath);
    await file.writeAsBytes(bytes);
  }
}
