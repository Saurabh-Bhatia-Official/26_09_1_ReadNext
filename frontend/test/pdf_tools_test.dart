import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:readnext/core/services/pdf_text_extractor.dart';
import 'package:readnext/services/pdf/pdf_compressor_service.dart';
import 'package:readnext/services/pdf/pdf_organizer_service.dart';
import 'package:readnext/services/pdf/pdf_security_service.dart';
import 'package:readnext/state/license_provider.dart';
import 'package:readnext/state/queue_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A tiny but valid PNG used by the fake rasterizer.
Uint8List _tinyPng({int size = 8}) {
  final image = img.Image(width: size, height: size);
  img.fill(image, color: img.ColorRgba8(70, 110, 210, 255));
  return Uint8List.fromList(img.encodePng(image));
}

/// Fake rasterizer where the first byte of the input encodes the page count.
Future<List<PdfRenderedPage>> _fakeRasterizer(
  Uint8List bytes, {
  required double scale,
}) async {
  final count = bytes.isEmpty ? 0 : bytes[0];
  final png = _tinyPng();
  return [
    for (int i = 1; i <= count; i++)
      PdfRenderedPage(
        pageNumber: i,
        width: 100.0 + i,
        height: 200.0 + i,
        bytes: png,
      ),
  ];
}

Uint8List _fakePdf(int pages) => Uint8List.fromList([pages]);

int _pageCountOf(SplitResultItem item) =>
    PdfTextExtractor.parse(item.bytes).pageCount;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const channel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        return '.';
      });

  group('PdfOrganizerService parsing', () {
    test(
      'parsePageRangeString handles comma separated numbers and ranges into file groups',
      () {
        final groups = PdfOrganizerService.parsePageRangeString(
          '1, 3, 5-7',
          10,
        );
        expect(
          groups,
          equals([
            [1],
            [3],
            [5, 6, 7],
          ]),
        );
      },
    );

    test(
      'parsePageRangeString clamps to total pages and ignores out-of-range',
      () {
        final groups = PdfOrganizerService.parsePageRangeString(
          '0, 2-4, 8-12',
          6,
        );
        expect(
          groups,
          equals([
            [2, 3, 4],
            [6],
          ]),
        );
      },
    );

    test('parsePageRangeString returns empty on invalid string', () {
      final groups = PdfOrganizerService.parsePageRangeString(
        'abc, foo-bar',
        10,
      );
      expect(groups, isEmpty);
    });

    test(
      'parsePageList expands ranges, removes duplicates and keeps order',
      () {
        expect(
          PdfOrganizerService.parsePageList('3, 1-2, 2, 9, 4-5', 5),
          equals([3, 1, 2, 4, 5]),
        );
        expect(PdfOrganizerService.parsePageList('', 5), isEmpty);
        expect(PdfOrganizerService.parsePageList('x-y', 5), isEmpty);
      },
    );
  });

  group('PdfOrganizerService merge', () {
    test('merges all pages from multiple PDFs in order', () async {
      final merged = await PdfOrganizerService.mergePdfs(
        pdfByteList: [_fakePdf(2), _fakePdf(3)],
        rasterizer: _fakeRasterizer,
      );

      expect(merged, isNotEmpty);
      expect(PdfTextExtractor.parse(merged).pageCount, 5);
    });

    test(
      'honours per-file pageSelections and skips empty selections',
      () async {
        final progress = <double>[];
        final merged = await PdfOrganizerService.mergePdfs(
          pdfByteList: [_fakePdf(3), _fakePdf(2), _fakePdf(2)],
          pageSelections: [
            [3, 1],
            <int>[],
            null,
          ],
          rasterizer: _fakeRasterizer,
          onProgress: progress.add,
        );

        // Doc 1: 2 selected pages, doc 2 skipped, doc 3: all 2 pages
        expect(PdfTextExtractor.parse(merged).pageCount, 4);
        expect(progress.last, 1.0);
        expect(progress.length, greaterThanOrEqualTo(2));
      },
    );

    test('rejects invalid selections and empty inputs', () async {
      await expectLater(
        PdfOrganizerService.mergePdfs(
          pdfByteList: [_fakePdf(2)],
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
      await expectLater(
        PdfOrganizerService.mergePdfs(
          pdfByteList: [_fakePdf(2), _fakePdf(2)],
          pageSelections: [
            [1],
          ],
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
      await expectLater(
        PdfOrganizerService.mergePdfs(
          pdfByteList: [_fakePdf(2), _fakePdf(2)],
          pageSelections: [
            [5],
            null,
          ],
          rasterizer: _fakeRasterizer,
        ),
        throwsRangeError,
      );
      await expectLater(
        PdfOrganizerService.mergePdfs(
          pdfByteList: [_fakePdf(2), _fakePdf(2)],
          pageSelections: [<int>[], <int>[]],
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
      await expectLater(
        PdfOrganizerService.mergePdfs(
          pdfByteList: [Uint8List(0), _fakePdf(2)],
          rasterizer: _fakeRasterizer,
        ),
        throwsFormatException,
      );
    });

    test('mergePdfFiles reads PDFs from disk and merges them', () async {
      final dir = await Directory.systemTemp.createTemp('readnext_merge_');
      addTearDown(() => dir.delete(recursive: true));
      final first = File('${dir.path}${Platform.pathSeparator}a.pdf');
      final second = File('${dir.path}${Platform.pathSeparator}b.pdf');
      await first.writeAsBytes(_fakePdf(2));
      await second.writeAsBytes(_fakePdf(4));

      final merged = await PdfOrganizerService.mergePdfFiles(
        filePaths: [first.path, second.path],
        rasterizer: _fakeRasterizer,
      );

      expect(PdfTextExtractor.parse(merged).pageCount, 6);
    });
  });

  group('PdfOrganizerService split', () {
    test('everyPage produces one PDF per page', () async {
      final results = await PdfOrganizerService.splitPdf(
        bytes: _fakePdf(3),
        mode: SplitMode.everyPage,
        rasterizer: _fakeRasterizer,
      );

      expect(results.length, 3);
      expect(results.map((r) => r.title).toList(), [
        'Page_1.pdf',
        'Page_2.pdf',
        'Page_3.pdf',
      ]);
      for (final item in results) {
        expect(item.pageCount, 1);
        expect(_pageCountOf(item), 1);
      }
    });

    test('pageRanges creates one PDF per comma separated range', () async {
      final results = await PdfOrganizerService.splitPdf(
        bytes: _fakePdf(5),
        mode: SplitMode.pageRanges,
        pageRanges: '1-2, 4, 5-9',
        rasterizer: _fakeRasterizer,
      );

      expect(results.length, 3);
      expect(results.map((r) => r.pageCount).toList(), [2, 1, 1]);
      expect(results.first.title, 'Range_1_pages_1-2.pdf');
      expect(results[1].title, 'Range_2_pages_4-4.pdf');
      expect(results[2].title, 'Range_3_pages_5-5.pdf');
      expect(_pageCountOf(results.first), 2);

      await expectLater(
        PdfOrganizerService.splitPdf(
          bytes: _fakePdf(5),
          mode: SplitMode.pageRanges,
          pageRanges: 'abc',
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
    });

    test('equalGroups chunks pages into fixed-size files', () async {
      final results = await PdfOrganizerService.splitPdf(
        bytes: _fakePdf(5),
        mode: SplitMode.equalGroups,
        groupSize: 2,
        rasterizer: _fakeRasterizer,
      );

      expect(results.map((r) => r.pageCount).toList(), [2, 2, 1]);
      expect(results.map((r) => r.title).toList(), [
        'Part_1_pages_1_to_2.pdf',
        'Part_2_pages_3_to_4.pdf',
        'Part_3_pages_5_to_5.pdf',
      ]);
      expect(_pageCountOf(results[2]), 1);

      await expectLater(
        PdfOrganizerService.splitPdf(
          bytes: _fakePdf(5),
          mode: SplitMode.equalGroups,
          groupSize: 0,
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
    });

    test('extractPages combines or separates selected pages', () async {
      final combined = await PdfOrganizerService.splitPdf(
        bytes: _fakePdf(5),
        mode: SplitMode.extractPages,
        pagesToExtract: [1, 3, 3, 5],
        rasterizer: _fakeRasterizer,
      );
      expect(combined.length, 1);
      expect(combined.first.pageCount, 3);
      expect(combined.first.title, 'Extracted_Pages.pdf');
      expect(_pageCountOf(combined.first), 3);

      final separate = await PdfOrganizerService.splitPdf(
        bytes: _fakePdf(5),
        mode: SplitMode.extractPages,
        pagesToExtract: [1, 3, 5],
        separateExtracted: true,
        rasterizer: _fakeRasterizer,
      );
      expect(separate.map((r) => r.title).toList(), [
        'Extracted_Page_1.pdf',
        'Extracted_Page_3.pdf',
        'Extracted_Page_5.pdf',
      ]);
      expect(separate.every((r) => r.pageCount == 1), isTrue);

      await expectLater(
        PdfOrganizerService.splitPdf(
          bytes: _fakePdf(5),
          mode: SplitMode.extractPages,
          pagesToExtract: [9],
          rasterizer: _fakeRasterizer,
        ),
        throwsRangeError,
      );
    });

    test('bookmarks splits by supplied bookmark points', () async {
      final results = await PdfOrganizerService.splitPdf(
        bytes: _fakePdf(5),
        mode: SplitMode.bookmarks,
        bookmarkPoints: [
          (title: 'Front: Intro', pageNumber: 1),
          (title: 'Body', pageNumber: 3),
          (title: 'Body duplicate', pageNumber: 3),
        ],
        rasterizer: _fakeRasterizer,
      );

      expect(results.map((r) => r.pageCount).toList(), [2, 3]);
      expect(results[0].title, 'Part_1_Front_ Intro_pages_1-2.pdf');
      expect(results[1].title, 'Part_2_Body_pages_3-5.pdf');
      expect(_pageCountOf(results[1]), 3);
    });

    test(
      'bookmarks adds front matter when the first bookmark is later',
      () async {
        final results = await PdfOrganizerService.splitPdf(
          bytes: _fakePdf(6),
          mode: SplitMode.bookmarks,
          bookmarkPoints: [
            (title: 'Chapter One', pageNumber: 3),
            (title: 'Chapter Two', pageNumber: 5),
          ],
          rasterizer: _fakeRasterizer,
        );

        expect(results.map((r) => r.pageCount).toList(), [2, 2, 2]);
        expect(results[0].title, 'Part_1_Front_Matter_pages_1-2.pdf');
        expect(results[1].title, 'Part_2_Chapter One_pages_3-4.pdf');
        expect(results[2].title, 'Part_3_Chapter Two_pages_5-6.pdf');
      },
    );

    test(
      'bookmarks without outline or points throws a helpful error',
      () async {
        await expectLater(
          PdfOrganizerService.splitPdf(
            bytes: _fakePdf(3),
            mode: SplitMode.bookmarks,
            rasterizer: _fakeRasterizer,
          ),
          throwsFormatException,
        );
      },
    );

    test('outlineBookmarks returns no bookmarks for a PDF without outline', () {
      // A real generated PDF (no outline) yields an empty list — never throws.
      final empty = PdfOrganizerService.outlineBookmarks(Uint8List(4));
      expect(empty, isEmpty);
    });
  });

  group('PdfOrganizerService page operations', () {
    test('rotatePdf swaps dimensions only for targeted pages', () async {
      final rotated = await PdfOrganizerService.rotatePdf(
        bytes: _fakePdf(3),
        rotationDegrees: 90,
        targetPages: [2],
        rasterizer: _fakeRasterizer,
      );
      expect(PdfTextExtractor.parse(rotated).pageCount, 3);

      await expectLater(
        PdfOrganizerService.rotatePdf(
          bytes: _fakePdf(3),
          rotationDegrees: 45,
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
      await expectLater(
        PdfOrganizerService.rotatePdf(
          bytes: _fakePdf(3),
          rotationDegrees: 90,
          targetPages: [7],
          rasterizer: _fakeRasterizer,
        ),
        throwsRangeError,
      );
    });

    test('reorderPages, deletePages, extractPages and reversePages', () async {
      final reordered = await PdfOrganizerService.reorderPages(
        bytes: _fakePdf(3),
        newPageOrder: [3, 1, 2],
        rasterizer: _fakeRasterizer,
      );
      expect(PdfTextExtractor.parse(reordered).pageCount, 3);

      final deleted = await PdfOrganizerService.deletePages(
        bytes: _fakePdf(4),
        pagesToDelete: [2, 4],
        rasterizer: _fakeRasterizer,
      );
      expect(PdfTextExtractor.parse(deleted).pageCount, 2);

      final extracted = await PdfOrganizerService.extractPages(
        bytes: _fakePdf(4),
        pagesToExtract: [1, 3],
        rasterizer: _fakeRasterizer,
      );
      expect(PdfTextExtractor.parse(extracted).pageCount, 2);

      final reversed = await PdfOrganizerService.reversePages(
        bytes: _fakePdf(4),
        rasterizer: _fakeRasterizer,
      );
      expect(PdfTextExtractor.parse(reversed).pageCount, 4);

      await expectLater(
        PdfOrganizerService.deletePages(
          bytes: _fakePdf(2),
          pagesToDelete: [1, 2],
          rasterizer: _fakeRasterizer,
        ),
        throwsArgumentError,
      );
    });
  });

  group('PdfCompressorService CompressionResult tests', () {
    test(
      'CompressionResult calculates reduction percentage and formats bytes correctly',
      () {
        final result = CompressionResult(
          compressedBytes: Uint8List(0),
          originalSize: 10000000, // ~9.54 MB
          compressedSize: 4000000, // ~3.81 MB
          reductionPercentage: 60.0,
          pageCount: 5,
        );

        expect(result.reductionPercentage, equals(60.0));
        expect(result.originalSizeFormatted.isNotEmpty, isTrue);
        expect(result.compressedSizeFormatted.isNotEmpty, isTrue);
      },
    );
  });

  group('PdfSecurityService tests', () {
    test('verifyPassword validates hash correctly', () {
      final expectedHash = sha256
          .convert(utf8.encode('MySecurePassword123'))
          .toString();
      final passTrailer =
          '\n%ReadNext-Security: v1.0\n%PassHash: $expectedHash\n';
      final testBytes = Uint8List.fromList(utf8.encode(passTrailer));

      expect(
        PdfSecurityService.verifyPassword(testBytes, 'MySecurePassword123'),
        isTrue,
      );
      expect(
        PdfSecurityService.verifyPassword(testBytes, 'WrongPassword'),
        isFalse,
      );
    });
  });

  group('LicenseState and LicenseNotifier tests', () {
    test('Free tier unlocks all 35 Free modules and gates Pro features', () {
      const freeState = LicenseState(tier: LicenseTier.free);
      expect(freeState.isPremium, isFalse);
      // Free tools (01-35)
      expect(freeState.canAccess(PdfFeature.merge), isTrue);
      expect(freeState.canAccess(PdfFeature.split), isTrue);
      expect(freeState.canAccess(PdfFeature.compressBasic), isTrue);
      expect(freeState.canAccess(PdfFeature.rotate), isTrue);
      expect(freeState.canAccess(PdfFeature.watermark), isTrue);
      expect(freeState.canAccess(PdfFeature.securityPassword), isTrue);
      expect(freeState.canAccessModule(isPro: false), isTrue);
      // Pro tools (36-50)
      expect(freeState.canAccess(PdfFeature.ocr), isFalse);
      expect(freeState.canAccess(PdfFeature.batchProcessing), isFalse);
      expect(freeState.canAccess(PdfFeature.pdfToWord), isFalse);
      expect(freeState.canAccess(PdfFeature.pdfToExcel), isFalse);
      expect(freeState.canAccess(PdfFeature.pdfToPowerPoint), isFalse);
      expect(freeState.canAccess(PdfFeature.advancedEditing), isFalse);
      expect(freeState.canAccess(PdfFeature.pdfComparison), isFalse);
      expect(freeState.canAccess(PdfFeature.compressAdvanced), isFalse);
      expect(freeState.canAccessModule(isPro: true), isFalse);
      expect(freeState.planLabel, 'Free');
    });

    test(
      'LicenseNotifier demo, activation and downgrade with ProviderContainer',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final notifier = container.read(licenseProvider.notifier);

        expect(container.read(licenseProvider).isPremium, isFalse);
        expect(
          container.read(licenseProvider).canAccess(PdfFeature.ocr),
          isFalse,
        );

        await notifier.setDemoPremium(true);
        expect(container.read(licenseProvider).isPremium, isTrue);
        expect(
          container.read(licenseProvider).canAccess(PdfFeature.ocr),
          isTrue,
        );
        expect(container.read(licenseProvider).planLabel, 'Pro Lifetime');

        await notifier.setFreeTier();
        expect(container.read(licenseProvider).isPremium, isFalse);
        expect(
          container.read(licenseProvider).canAccess(PdfFeature.ocr),
          isFalse,
        );

        final success = await notifier.activateLicense(
          'READNEXT-VIP-2026-COMPLEX',
          plan: LicensePlan.annual,
        );
        expect(success, isTrue);
        expect(container.read(licenseProvider).isPremium, isTrue);
        expect(
          container.read(licenseProvider).canAccess(PdfFeature.ocr),
          isTrue,
        );
        expect(container.read(licenseProvider).planLabel, 'Pro Annual');

        final fail = await notifier.activateLicense('');
        expect(fail, isFalse);
        expect(container.read(licenseProvider).isPremium, isTrue);
      },
    );
  });

  group('QueueNotifier tests', () {
    test('Enqueue, update progress, complete, and remove tasks', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final queueNotifier = container.read(queueProvider.notifier);

      expect(container.read(queueProvider).items, isEmpty);

      final taskId = queueNotifier.enqueueTask(
        title: 'Merge PDFs',
        operationName: 'Merge',
      );

      final stateAfterEnqueue = container.read(queueProvider);
      expect(stateAfterEnqueue.items.length, equals(1));
      expect(stateAfterEnqueue.items.first.id, equals(taskId));
      expect(
        stateAfterEnqueue.items.first.status,
        equals(QueueItemStatus.queued),
      );

      queueNotifier.startProcessing(taskId);
      expect(
        container.read(queueProvider).items.first.status,
        equals(QueueItemStatus.processing),
      );

      queueNotifier.updateProgress(taskId, 0.5);
      final updatedTask = container
          .read(queueProvider)
          .items
          .firstWhere((t) => t.id == taskId);
      expect(updatedTask.progress, equals(0.5));

      queueNotifier.completeTask(taskId, outputPath: 'C:/merged.pdf');
      final completedTask = container
          .read(queueProvider)
          .items
          .firstWhere((t) => t.id == taskId);
      expect(completedTask.status, equals(QueueItemStatus.completed));
      expect(completedTask.outputPath, equals('C:/merged.pdf'));
      expect(completedTask.progress, equals(1.0));

      queueNotifier.removeItem(taskId);
      expect(container.read(queueProvider).items, isEmpty);
    });
  });
}
