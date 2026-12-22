import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:readnext/core/services/pdf_engine_service.dart';

Future<Uint8List> _makePdf() async {
  final document = pw.Document();
  for (final text in ['Windows render page one', 'Windows render page two']) {
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        build: (_) => pw.Center(child: pw.Text(text)),
      ),
    );
  }
  return document.save();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Windows renderer supports repeated PDF split and merge', (
    tester,
  ) async {
    final engine = PdfEngineService();
    final original = await _makePdf();
    final firstSplit = await engine.splitPdf(original, '1,2');
    expect(firstSplit, hasLength(2));

    final secondSplit = <Uint8List>[];
    for (final part in firstSplit) {
      secondSplit.addAll(await engine.splitPdf(part, '1'));
    }

    final merged = await engine.mergePdfs(secondSplit);
    expect((await engine.inspectPdf(merged)).pageCount, 2);
  });
}
