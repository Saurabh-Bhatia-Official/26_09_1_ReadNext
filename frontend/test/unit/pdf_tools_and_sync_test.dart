import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:readnext/core/database/readnext_db.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
