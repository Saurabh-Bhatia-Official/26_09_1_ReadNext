import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:readnext/core/services/pdf_engine_service.dart';
import 'package:readnext/core/services/pdf_text_extractor.dart';

Future<Uint8List> _samplePdf(String text) async {
  final doc = pw.Document();
  doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text(text))));
  return doc.save();
}

void main() {
  test('PdfTextExtractor extracts text from generated PDF and comparePdfs detects diffs', () async {
    final left = await _samplePdf('ReadNext Contract Version One');
    final right = await _samplePdf('ReadNext Contract Version Two');

    final parsedLeft = PdfTextExtractor.parse(left);
    expect(parsedLeft.pageCount, 1);
    expect(parsedLeft.fullText, contains('Version One'));

    final engine = PdfEngineService();
    final diff = await engine.comparePdfs(left, right);
    expect(diff.leftPages, 1);
    expect(diff.rightPages, 1);
    expect(diff.changedPages, 1);
  });

  test('convertPdfToOffice builds valid DOCX, XLSX, and PPTX ZIP archives', () async {
    final pdf = await _samplePdf('Quarterly Revenue Report');
    final engine = PdfEngineService();

    for (final fmt in ['docx', 'xlsx', 'pptx']) {
      final out = await engine.convertPdfToOffice(pdf, format: fmt);
      expect(out.length, greaterThan(200));
      expect(String.fromCharCodes(out.take(2)), 'PK');
      final archive = ZipDecoder().decodeBytes(out);
      expect(archive.files.any((f) => f.name == '[Content_Types].xml'), isTrue);
    }
  });
}
