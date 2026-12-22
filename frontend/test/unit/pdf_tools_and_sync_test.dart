import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:readnext/core/database/readnext_db.dart';
import 'package:readnext/core/errors/app_error.dart';
import 'package:readnext/core/network/api_client.dart';
import 'package:readnext/core/services/pdf_engine_service.dart';
import 'package:readnext/core/services/pdf_text_extractor.dart';
import 'package:readnext/core/synchronization/sync_service.dart';
import 'package:readnext/data/repositories/library_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Uint8List> _samplePdf(String text) async {
  final doc = pw.Document();
  doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text(text))));
  return doc.save();
}

Future<Uint8List> _multiPagePdf(List<String> pageTexts) async {
  final doc = pw.Document();
  for (final text in pageTexts) {
    doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text(text))));
  }
  return doc.save();
}

Future<List<PdfRenderedPage>> _testRasterize(
  Uint8List bytes, {
  required double scale,
}) async {
  final pageCount = PdfTextExtractor.parse(bytes).pageCount;
  final pngBytes = Uint8List.fromList(
    img.encodePng(img.Image(width: 4, height: 4)),
  );
  return List.generate(
    pageCount,
    (_) => (width: 612, height: 792, pngBytes: pngBytes),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'merge and repeated splits preserve page count and page selection',
    () async {
      final engine = PdfEngineService(pageRasterizer: _testRasterize);
      final source = await _multiPagePdf([
        'Page one',
        'Page two',
        'Page three',
      ]);

      final firstSplit = await engine.splitPdf(source, '1-2, 3');
      expect(firstSplit, hasLength(2));
      expect((await engine.inspectPdf(firstSplit[0])).pageCount, 2);
      expect((await engine.inspectPdf(firstSplit[1])).pageCount, 1);

      final secondSplit = await engine.splitPdf(source, '2, 3');
      expect(secondSplit, hasLength(2));
      expect((await engine.inspectPdf(secondSplit[0])).pageCount, 1);
      expect((await engine.inspectPdf(secondSplit[1])).pageCount, 1);

      final merged = await engine.mergePdfs([firstSplit[0], secondSplit[0]]);
      expect((await engine.inspectPdf(merged)).pageCount, 3);
    },
  );

  test(
    'online split returns validated lossless PDF parts from the backend archive',
    () async {
      final source = await _multiPagePdf([
        'Original page one',
        'Original page two',
        'Original page three',
      ]);
      final firstPart = await _multiPagePdf([
        'Original page one',
        'Original page two',
      ]);
      final secondPart = await _multiPagePdf(['Original page three']);
      final archive = Archive()
        ..addFile(ArchiveFile('split_part_1.pdf', firstPart.length, firstPart))
        ..addFile(ArchiveFile('split_part_2.pdf', secondPart.length, secondPart));
      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
      var requestSent = false;
      final client = ApiClient(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/pdf/split');
          final body = latin1.decode(request.bodyBytes);
          expect(body, contains('name="ranges"'));
          expect(body, contains('1-2,3'));
          expect(body, contains('name="file"; filename="input.pdf"'));
          requestSent = true;
          return http.Response.bytes(
            zipBytes,
            200,
            headers: {'content-type': 'application/octet-stream'},
          );
        }),
        baseUrl: 'http://localhost:8086/api',
      )..setToken('test-token');

      final parts = await PdfEngineService(apiClient: client).splitPdf(
        source,
        '1-2,3',
      );

      expect(requestSent, isTrue);
      expect(parts, hasLength(2));
      expect(
        (await PdfEngineService().inspectPdf(parts[0])).pageCount,
        2,
      );
      expect(
        (await PdfEngineService().inspectPdf(parts[1])).pageCount,
        1,
      );
      expect(
        PdfTextExtractor.parse(parts[0]).fullText,
        contains('Original page two'),
      );
      expect(
        PdfTextExtractor.parse(parts[1]).fullText,
        contains('Original page three'),
      );
    },
  );

  test(
    'offline PDF operations reject invalid pages and image inputs',
    () async {
      final engine = PdfEngineService(pageRasterizer: _testRasterize);
      final source = await _multiPagePdf(['Page one', 'Page two']);

      await expectLater(
        engine.reorderOrExtractPages(source, [1, 3]),
        throwsA(isA<RangeError>()),
      );
      await expectLater(
        engine.rotatePages(source, [0], 90),
        throwsA(isA<RangeError>()),
      );
      await expectLater(
        engine.pdfToImages(source, selectedPages: [3]),
        throwsA(isA<RangeError>()),
      );
      await expectLater(
        engine.imagesToPdf([
          Uint8List.fromList([0, 1, 2]),
        ]),
        throwsA(isA<FormatException>()),
      );

      final redacted = await engine.applyPermanentRedactions(source, [
        (pageNumber: 1, x: 1, y: 1, w: 0.2, h: 0.2),
      ]);
      expect((await engine.inspectPdf(redacted)).pageCount, 2);

      final emptyRenderer = PdfEngineService(
        pageRasterizer: (_, {required scale}) async => [],
      );
      await expectLater(
        emptyRenderer.compressPdf(source),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'offline PDF transforms preserve pages and selected image indexes',
    () async {
      final engine = PdfEngineService(pageRasterizer: _testRasterize);
      final source = await _multiPagePdf(['Page one', 'Page two']);

      final compressed = await engine.compressPdf(source);
      final rotated = await engine.rotatePages(source, [2], 90);
      final reordered = await engine.reorderOrExtractPages(source, [2, 1]);
      final watermarked = await engine.addWatermark(
        source,
        text: 'CONFIDENTIAL',
      );
      final numbered = await engine.addPageNumbersAndHeaderFooter(
        source,
        headerText: 'ReadNext',
        footerText: 'Confidential',
      );
      final jpegPages = await engine.pdfToImages(
        source,
        format: 'jpeg',
        selectedPages: [2],
      );

      expect((await engine.inspectPdf(compressed)).pageCount, 2);
      expect((await engine.inspectPdf(rotated)).pageCount, 2);
      expect((await engine.inspectPdf(reordered)).pageCount, 2);
      expect((await engine.inspectPdf(watermarked)).pageCount, 2);
      expect((await engine.inspectPdf(numbered)).pageCount, 2);
      expect(jpegPages, hasLength(1));
      expect(jpegPages.single.pageNumber, 2);
      expect(img.decodeJpg(jpegPages.single.bytes), isNotNull);

      final edited = await engine.applyAdvancedTextEdit(
        source,
        pageNumber: 1,
        text: 'Approved',
      );
      expect((await engine.inspectPdf(edited)).pageCount, 2);
      final layout = await engine.exportWithLayoutAndFormValues(
        source,
        formValues: {'Reviewer': 'Ada'},
      );
      expect((await engine.inspectPdf(layout)).pageCount, 2);
      final repaired = await engine.repairPdf(source);
      expect(repaired.repaired, isTrue);
      expect(repaired.pagesRecovered, 2);
      expect((await engine.inspectPdf(repaired.bytes!)).pageCount, 2);
    },
  );

  test(
    'interactive PDF form fields are sent to the authenticated API',
    () async {
      final pdfBytes = await _samplePdf('Form source');
      final expectedOutput = Uint8List.fromList(
        '%PDF-1.7\nform-output'.codeUnits,
      );
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/pdf/pro/forms');
          expect(request, isA<http.Request>());
          final body = latin1.decode(request.bodyBytes);
          expect(body, contains('"name":"customer_name"'));
          expect(body, contains('"label":"Customer name"'));
          expect(body, contains('"required":true'));
          expect(body, contains('"customer_name":"Ada Lovelace"'));
          return http.Response.bytes(
            expectedOutput,
            200,
            headers: {'content-type': 'application/pdf'},
          );
        }),
        baseUrl: 'http://localhost:8086/api',
      )..setToken('test-token');

      final result = await PdfEngineService(apiClient: apiClient)
          .createOrFillFormOnline(
            pdfBytes: pdfBytes,
            fileName: 'form.pdf',
            fields: [
              {
                'name': 'customer_name',
                'label': 'Customer name',
                'required': true,
                'page': 1,
                'x': 36,
                'y': 742,
                'w': 523,
                'h': 24,
              },
            ],
            values: {'customer_name': 'Ada Lovelace'},
          );

      expect(result, orderedEquals(expectedOutput));
    },
  );

  test(
    'digital signature and verification use the authenticated backend',
    () async {
      final pdfBytes = await _samplePdf('Signature source');
      final signedBytes = Uint8List.fromList('%PDF-1.7\nsigned'.codeUnits);
      final client = ApiClient(
        client: MockClient((request) async {
          final body = latin1.decode(request.bodyBytes);
          if (request.url.path == '/api/v1/pdf/pro/sign') {
            expect(body, contains('signerName'));
            expect(body, contains('Alice Reader'));
            expect(body, contains('signature.png'));
            return http.Response.bytes(
              signedBytes,
              200,
              headers: {'content-type': 'application/pdf'},
            );
          }
          expect(request.url.path, '/api/v1/pdf/pro/sign/verify');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'hasSignatures': true,
                'signatures': [
                  {
                    'signerName': 'Alice Reader',
                    'reason': 'Approval',
                    'signingCertificate': 'CN=ReadNext Test',
                    'cryptographicallyValid': true,
                  },
                ],
              },
            }),
            200,
          );
        }),
        baseUrl: 'http://localhost:8086/api',
      )..setToken('test-token');
      final engine = PdfEngineService(apiClient: client);

      final signed = await engine.applyDigitalSignature(
        pdfBytes,
        fileName: 'source.pdf',
        signerName: 'Alice Reader',
        reason: 'Approval',
        pageNumber: 1,
        signaturePngBytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(signed, orderedEquals(signedBytes));
      final result = await engine.verifyDigitalSignaturesOnline(
        pdfBytes: signed,
        fileName: 'signed.pdf',
      );
      expect(
        ((result['data'] as Map<String, dynamic>)['signatures']
                as List<dynamic>)
            .single['cryptographicallyValid'],
        isTrue,
      );
    },
  );

  test(
    'PDF server errors are surfaced instead of silently falling back locally',
    () async {
      final pdf = await _samplePdf('ReadNext API error test');
      final client = ApiClient(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': false,
              'message': 'Pro subscription required.',
              'errorCode': 'PRO_REQUIRED',
            }),
            402,
          ),
        ),
        baseUrl: 'http://localhost:8086/api',
      )..setToken('test-token');

      await expectLater(
        PdfEngineService(apiClient: client).repairPdf(pdf),
        throwsA(
          isA<AppError>().having((error) => error.code, 'code', 'PRO_REQUIRED'),
        ),
      );
    },
  );

  test('API client rejects malformed successful responses', () async {
    final client = ApiClient(
      client: MockClient((_) async => http.Response('not-json', 200)),
      baseUrl: 'http://localhost:8086/api',
    );

    await expectLater(
      client.getJson('/auth/me'),
      throwsA(
        isA<AppError>().having(
          (error) => error.code,
          'code',
          'INVALID_RESPONSE',
        ),
      ),
    );
  });

  test('multipart byte requests use the configured HTTP client', () async {
    var requestCount = 0;
    final client = ApiClient(
      client: MockClient((_) async {
        requestCount++;
        return http.Response.bytes([1, 2, 3], 200);
      }),
      baseUrl: 'http://localhost:8086/api',
    );

    final result = await client.postMultipartBytes(
      '/v1/pdf/merge',
      files: [
        (field: 'files', fileName: 'one.pdf', bytes: Uint8List.fromList([1])),
      ],
    );

    expect(requestCount, 1);
    expect(result, [1, 2, 3]);
  });

  test(
    'PdfTextExtractor extracts text from generated PDF and comparePdfs detects diffs',
    () async {
      final left = await _samplePdf('ReadNext Contract Version One');
      final right = await _samplePdf('ReadNext Contract Version Two');

      final parsedLeft = PdfTextExtractor.parse(left);
      expect(parsedLeft.pageCount, 1);
      expect(parsedLeft.fullText, contains('Version One'));

      final searchablePdf = await _samplePdf('TARGET target TARGET');
      final extractedSearchText = PdfTextExtractor.parse(
        searchablePdf,
      ).pageTexts.single;
      expect(
        RegExp(
          'target',
          caseSensitive: false,
        ).allMatches(extractedSearchText).length,
        3,
      );

      final engine = PdfEngineService();
      final diff = await engine.comparePdfs(left, right);
      expect(diff.leftPages, 1);
      expect(diff.rightPages, 1);
      expect(diff.changedPages, 1);
    },
  );

  test(
    'PdfTextExtractor maps hex text and nested outline destinations to actual pages',
    () {
      final pdf = '''
1 0 obj << /Type /Catalog /Pages 2 0 R /Outlines 5 0 R >> endobj
2 0 obj << /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >> endobj
3 0 obj << /Type /Page /Parent 2 0 R /Resources << /Font << /F1 10 0 R >> >> /Contents 6 0 R >> endobj
4 0 obj << /Type /Page /Parent 2 0 R /Contents 13 0 R >> endobj
5 0 obj << /Type /Outlines /First 7 0 R >> endobj
7 0 obj << /Title (Chapter) /Parent 5 0 R /Dest [4 0 R /Fit] /First 9 0 R /Next 8 0 R >> endobj
8 0 obj << /Title (Second Chapter) /Parent 5 0 R /Dest [3 0 R /Fit] >> endobj
9 0 obj << /Title (Nested Section) /Parent 7 0 R /Dest [3 0 R /Fit] >> endobj
10 0 obj << /Type /Font /ToUnicode 12 0 R >> endobj
12 0 obj << >> stream
2 beginbfchar
<0048> <0048>
<0069> <0069>
endbfchar
endstream endobj
6 0 obj << >> stream
BT /F1 12 Tf <00480069> Tj ET
endstream endobj
13 0 obj << >> stream
BT (Second page text) Tj ET
endstream endobj
''';
      final parsed = PdfTextExtractor.parse(
        Uint8List.fromList(latin1.encode(pdf)),
      );
      expect(parsed.pageCount, 2);
      expect(parsed.pageTexts.first, contains('Hi'));
      expect(parsed.pageTexts.last, contains('Second page text'));
      expect(
        parsed.outlineTitles.map(
          (item) => (item.title, item.pageNumber, item.level),
        ),
        [('Chapter', 2, 0), ('Nested Section', 1, 1), ('Second Chapter', 1, 0)],
      );
    },
  );

  test(
    'PdfTextExtractor handles inherited font resources, WinAnsi hex text, and quote operators',
    () {
      final pdf = r'''
1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj
2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 /Resources 7 0 R >> endobj
3 0 obj << /Type /Page /Parent 2 0 R /Contents 5 0 R >> endobj
4 0 obj << /Type /Font /Subtype /Type0 /Encoding /WinAnsiEncoding >> endobj
5 0 obj << >> stream
BT /F1 12 Tf <48692080776F726C64> Tj (Second\040phrase) ' 100 200 (Third phrase) " ET
endstream endobj
7 0 obj << /Font 8 0 R >> endobj
8 0 obj << /F1 4 0 R >> endobj
''';
      final parsed = PdfTextExtractor.parse(
        Uint8List.fromList(latin1.encode(pdf)),
      );
      expect(parsed.pageTexts, hasLength(1));
      expect(parsed.pageTexts.single, contains('Hi €world'));
      expect(parsed.pageTexts.single, contains('Second phrase'));
      expect(parsed.pageTexts.single, contains('Third phrase'));

      final cmapPdf = r'''
1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj
2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj
3 0 obj << /Type /Page /Parent 2 0 R /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >> endobj
4 0 obj << /Type /Font /ToUnicode 6 0 R >> endobj
5 0 obj << >> stream
BT /F1 12 Tf <000100020003> Tj ET
endstream endobj
6 0 obj << >> stream
4 beginbfrange
<0001> <0003> [<0041> <0042> <0043>]
endbfrange
endstream endobj
''';
      final cmapParsed = PdfTextExtractor.parse(
        Uint8List.fromList(latin1.encode(cmapPdf)),
      );
      expect(cmapParsed.pageTexts.single, contains('ABC'));
    },
  );

  test(
    'convertPdfToOffice builds valid DOCX, XLSX, and PPTX ZIP archives',
    () async {
      final pdf = await _samplePdf('Quarterly Revenue Report');
      final engine = PdfEngineService();

      for (final fmt in ['docx', 'xlsx', 'pptx']) {
        final out = await engine.convertPdfToOffice(pdf, format: fmt);
        expect(out.length, greaterThan(200));
        expect(String.fromCharCodes(out.take(2)), 'PK');
        final archive = ZipDecoder().decodeBytes(out);
        expect(
          archive.files.any((f) => f.name == '[Content_Types].xml'),
          isTrue,
        );
      }
    },
  );

  test(
    'SyncService pushes local outbox, clears applied items, and pulls remote changes',
    () async {
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (d, _) => ReadNextDatabase.createSchemaForTest(d),
        ),
      );
      await ReadNextDatabase.instance.openForTest(db);
      final repo = LibraryRepository(dbProvider: ReadNextDatabase.instance);
      final user = await ReadNextDatabase.instance.registerLocalUser(
        username: 'sync_tester',
        password: 'password123',
      );

      final folder = await repo.saveFolder(
        userId: user.id,
        name: 'Offline Folder',
      );
      expect(await repo.pendingOutboxCount(user.id), 1);

      final mockClient = MockClient((req) async {
        if (req.url.path.endsWith('/health')) {
          return http.Response(jsonEncode({'success': true}), 200);
        }
        if (req.url.path.endsWith('/sync/push')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final changes = body['changes'] as List<dynamic>;
          expect(changes.length, 1);
          expect(changes.first['id'], folder.id);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'appliedCount': 1,
                'conflictCount': 0,
                'serverTimestamp': 1234567890,
                'conflicts': [],
                'appliedIds': [folder.id],
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/sync/pull')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'serverTimestamp': 1234567899,
                'folders': [
                  {
                    'id': folder.id,
                    'parentId': null,
                    'name': 'Offline Folder',
                    'color': 4280391411,
                    'createdAt': folder.createdAt,
                    'updatedAt': 1234567899,
                    'deletedAt': null,
                    'version': 1,
                  },
                ],
                'documents': [],
                'tags': [],
                'bookmarks': [],
                'annotations': [],
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final api = ApiClient(
        client: mockClient,
        baseUrl: 'http://localhost:8086/api',
      );
      api.setToken('test-jwt');
      final syncSvc = SyncService(
        apiClient: api,
        repository: repo,
        db: ReadNextDatabase.instance,
      );

      await syncSvc.start(user.id, isDemo: false);
      final ok = await syncSvc.syncNow();
      expect(ok, isTrue);
      expect(await repo.pendingOutboxCount(user.id), 0);
      expect(syncSvc.status.lastSyncedAt, 1234567899);

      final syncedFolders = await repo.listFolders(user.id);
      expect(syncedFolders.first.syncStatus, 'SYNCED');

      syncSvc.dispose();
      await db.close();
    },
  );
}
