import 'dart:math' as math;
import 'dart:typed_data';
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pfx;
import '../../core/services/pdf_text_extractor.dart';

enum ComparisonDiffType {
  identical,
  modified,
  added,
  removed,
}

class PageDiff {
  final int pageNumber;
  final ComparisonDiffType diffType;
  final String docAText;
  final String docBText;
  final List<String> addedWords;
  final List<String> removedWords;
  final Uint8List? pageAImage;
  final Uint8List? pageBImage;

  const PageDiff({
    required this.pageNumber,
    required this.diffType,
    required this.docAText,
    required this.docBText,
    required this.addedWords,
    required this.removedWords,
    this.pageAImage,
    this.pageBImage,
  });
}

class ComparisonResult {
  final int totalPagesA;
  final int totalPagesB;
  final int identicalCount;
  final int modifiedCount;
  final int addedCount;
  final int removedCount;
  final List<PageDiff> pageDiffs;

  const ComparisonResult({
    required this.totalPagesA,
    required this.totalPagesB,
    required this.identicalCount,
    required this.modifiedCount,
    required this.addedCount,
    required this.removedCount,
    required this.pageDiffs,
  });

  bool get hasDifferences => modifiedCount > 0 || addedCount > 0 || removedCount > 0;
  String get summary => hasDifferences
      ? '$modifiedCount page(s) modified, $addedCount page(s) added, $removedCount page(s) removed'
      : 'Documents are identical';
}

class PdfComparisonService {
  /// Compares two PDF documents and extracts side-by-side visual and textual differences.
  static Future<ComparisonResult> compareDocuments({
    required Uint8List bytesA,
    required Uint8List bytesB,
    void Function(double progress)? onProgress,
  }) async {
    final parsedA = PdfTextExtractor.parse(bytesA);
    final parsedB = PdfTextExtractor.parse(bytesB);

    pfx.PdfDocument? docA;
    pfx.PdfDocument? docB;
    try {
      docA = await pfx.PdfDocument.openData(bytesA);
      docB = await pfx.PdfDocument.openData(bytesB);
    } catch (_) {
      // Allow text-only comparison in headless environments where pdfx is unavailable.
    }

    final totalA = docA?.pagesCount ?? parsedA.pageCount;
    final totalB = docB?.pagesCount ?? parsedB.pageCount;
    final maxPages = math.max(totalA, totalB);

    final List<PageDiff> diffs = [];
    int identicalCount = 0;
    int modifiedCount = 0;
    int addedCount = 0;
    int removedCount = 0;

    for (int p = 1; p <= maxPages; p++) {
      Uint8List? imgA;
      Uint8List? imgB;
      String textA = '';
      String textB = '';

      if (p <= totalA) {
        if (docA != null) {
          final pageA = await docA.getPage(p);
          final renderedA = await pageA.render(
            width: 300,
            height: 420,
            format: pfx.PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
          await pageA.close();
          imgA = renderedA?.bytes;
        }
        textA = p <= parsedA.pageTexts.length ? parsedA.pageTexts[p - 1] : '';
      }

      if (p <= totalB) {
        if (docB != null) {
          final pageB = await docB.getPage(p);
          final renderedB = await pageB.render(
            width: 300,
            height: 420,
            format: pfx.PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
          await pageB.close();
          imgB = renderedB?.bytes;
        }
        textB = p <= parsedB.pageTexts.length ? parsedB.pageTexts[p - 1] : '';
      }

      ComparisonDiffType diffType;
      final List<String> addedWords = [];
      final List<String> removedWords = [];

      if (p > totalA) {
        diffType = ComparisonDiffType.added;
        addedCount++;
        addedWords.addAll(textB.split(RegExp(r'\s+')).where((s) => s.isNotEmpty));
      } else if (p > totalB) {
        diffType = ComparisonDiffType.removed;
        removedCount++;
        removedWords.addAll(textA.split(RegExp(r'\s+')).where((s) => s.isNotEmpty));
      } else {
        final wordsA = textA.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toSet();
        final wordsB = textB.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toSet();

        final added = wordsB.difference(wordsA);
        final removed = wordsA.difference(wordsB);

        if (added.isEmpty && removed.isEmpty && textA.trim() == textB.trim()) {
          diffType = ComparisonDiffType.identical;
          identicalCount++;
        } else {
          diffType = ComparisonDiffType.modified;
          modifiedCount++;
          addedWords.addAll(added);
          removedWords.addAll(removed);
        }
      }

      diffs.add(PageDiff(
        pageNumber: p,
        diffType: diffType,
        docAText: textA,
        docBText: textB,
        addedWords: addedWords,
        removedWords: removedWords,
        pageAImage: imgA,
        pageBImage: imgB,
      ));

      if (onProgress != null && maxPages > 0) onProgress(p / maxPages);
    }

    await docA?.close();
    await docB?.close();

    return ComparisonResult(
      totalPagesA: totalA,
      totalPagesB: totalB,
      identicalCount: identicalCount,
      modifiedCount: modifiedCount,
      addedCount: addedCount,
      removedCount: removedCount,
      pageDiffs: diffs,
    );
  }

  /// Builds a PDF comparison report containing summary and page-by-page diffs.
  static Future<Uint8List> buildReportPdf({
    required ComparisonResult result,
    required String docAName,
    required String docBName,
  }) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: pw_pdf.PdfPageFormat.a4,
        build: (_) => [
          pw.Header(
            level: 0,
            text: 'ReadNext PDF Comparison Report',
          ),
          pw.Text('Original (A): $docAName (${result.totalPagesA} pages)'),
          pw.Text('Modified (B): $docBName (${result.totalPagesB} pages)'),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: pw_pdf.PdfColors.grey600),
            ),
            child: pw.Text(
              'Summary: ${result.summary}\n'
              'Identical: ${result.identicalCount} · Modified: ${result.modifiedCount} · '
              'Added: ${result.addedCount} · Removed: ${result.removedCount}',
            ),
          ),
          pw.SizedBox(height: 14),
          for (final d in result.pageDiffs)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 10),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: pw_pdf.PdfColors.grey400),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Page ${d.pageNumber} — ${d.diffType.name.toUpperCase()}',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                  if (d.addedWords.isNotEmpty)
                    pw.Text(
                      '+ Added: ${d.addedWords.take(25).join(', ')}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: pw_pdf.PdfColors.green800,
                      ),
                    ),
                  if (d.removedWords.isNotEmpty)
                    pw.Text(
                      '- Removed: ${d.removedWords.take(25).join(', ')}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: pw_pdf.PdfColors.red800,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    return doc.save();
  }
}
