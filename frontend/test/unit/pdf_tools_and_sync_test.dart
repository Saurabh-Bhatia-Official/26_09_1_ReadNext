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

  test('SyncService pushes local outbox, clears applied items, and pulls remote changes', () async {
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
    final user = await ReadNextDatabase.instance.registerLocalUser(username: 'sync_tester', password: 'password123');

    final folder = await repo.saveFolder(userId: user.id, name: 'Offline Folder');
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
                }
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

    final api = ApiClient(client: mockClient, baseUrl: 'http://localhost:8086/api');
    api.setToken('test-jwt');
    final syncSvc = SyncService(apiClient: api, repository: repo, db: ReadNextDatabase.instance);

    await syncSvc.start(user.id, isDemo: false);
    final ok = await syncSvc.syncNow();
    expect(ok, isTrue);
    expect(await repo.pendingOutboxCount(user.id), 0);
    expect(syncSvc.status.lastSyncedAt, 1234567899);

    final syncedFolders = await repo.listFolders(user.id);
    expect(syncedFolders.first.syncStatus, 'SYNCED');

    syncSvc.dispose();
    await db.close();
  });
}
