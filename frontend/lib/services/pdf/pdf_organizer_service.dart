import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pfx;

import '../../core/services/pdf_text_extractor.dart';

enum SplitMode { everyPage, pageRanges, equalGroups, extractPages, bookmarks }

class SplitResultItem {
  final String title;
  final Uint8List bytes;
  final int pageCount;

  SplitResultItem({
    required this.title,
    required this.bytes,
    required this.pageCount,
  });
}

/// A single rasterised PDF page. Pages are rendered once and then assembled
/// into any output document (merge / split / rotate / reorder).
class PdfRenderedPage {
  final int pageNumber;
  final double width;
  final double height;
  final Uint8List bytes;

  const PdfRenderedPage({
    required this.pageNumber,
    required this.width,
    required this.height,
    required this.bytes,
  });
}

/// Rasterises every page of a PDF. Injected in tests; production uses pdfx.
typedef PdfRasterizer =
    Future<List<PdfRenderedPage>> Function(
      Uint8List bytes, {
      required double scale,
    });

class PdfOrganizerService {
  PdfOrganizerService._();

  /// Default page rasterizer backed by the native pdfx renderer.
  static Future<List<PdfRenderedPage>> rasterizeWithPdfx(
    Uint8List bytes, {
    double scale = 2.0,
  }) async {
    if (bytes.isEmpty) {
      throw const FormatException('The selected PDF file is empty.');
    }
    final doc = await pfx.PdfDocument.openData(bytes);
    try {
      final pageCount = doc.pagesCount;
      if (pageCount < 1) {
        throw const FormatException('The selected PDF contains no pages.');
      }
      final pages = <PdfRenderedPage>[];
      for (int pageNum = 1; pageNum <= pageCount; pageNum++) {
        final page = await doc.getPage(pageNum);
        try {
          final width = page.width;
          final height = page.height;
          if (!width.isFinite ||
              !height.isFinite ||
              width <= 0 ||
              height <= 0) {
            throw StateError('Page $pageNum has invalid dimensions.');
          }
          final targetW = (width * scale).clamp(64.0, 4096.0).toDouble();
          final targetH = (height * scale).clamp(64.0, 4096.0).toDouble();
          final image = await page.render(
            width: targetW,
            height: targetH,
            format: pfx.PdfPageImageFormat.png,
          );
          if (image == null || image.bytes.isEmpty) {
            throw StateError('Unable to render PDF page $pageNum.');
          }
          pages.add(
            PdfRenderedPage(
              pageNumber: pageNum,
              width: width,
              height: height,
              bytes: image.bytes,
            ),
          );
        } finally {
          await page.close();
        }
      }
      if (pages.isEmpty) {
        throw const FormatException('The selected PDF contains no pages.');
      }
      return pages;
    } finally {
      await doc.close();
    }
  }

  static Future<Uint8List> _buildPdfFromRendered(
    List<PdfRenderedPage> pages,
  ) async {
    if (pages.isEmpty) {
      throw ArgumentError('At least one page is required to build a PDF.');
    }
    final doc = pw.Document();
    for (final page in pages) {
      doc.addPage(
        pw.Page(
          pageFormat: pw_pdf.PdfPageFormat(page.width, page.height),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Image(pw.MemoryImage(page.bytes), fit: pw.BoxFit.fill),
          ),
        ),
      );
    }
    return doc.save();
  }

  static Uint8List _safeBytes(List<int> bytes) =>
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes);

  // ───────────────────────────────── MERGE ─────────────────────────────────

  /// Merges multiple PDF files from disk into one combined PDF.
  static Future<Uint8List> mergePdfFiles({
    required List<String> filePaths,
    List<List<int>?>? pageSelections,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    if (filePaths.length < 2) {
      throw ArgumentError('At least two PDFs are required to merge.');
    }
    final List<Uint8List> byteList = [];
    for (final path in filePaths) {
      final file = File(path);
      if (!await file.exists()) {
        throw FileSystemException('Selected PDF no longer exists.', path);
      }
      byteList.add(await file.readAsBytes());
    }
    return mergePdfs(
      pdfByteList: byteList,
      pageSelections: pageSelections,
      rasterizer: rasterizer,
      onProgress: onProgress,
    );
  }

  /// Merges multiple PDF documents in the specified order.
  ///
  /// When [pageSelections] is supplied it must have the same length as
  /// [pdfByteList]. Each entry is either `null` (include every page of that
  /// document), a list of 1-based page numbers, or an empty list (skip the
  /// document entirely).
  static Future<Uint8List> mergePdfs({
    required List<Uint8List> pdfByteList,
    List<List<int>?>? pageSelections,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    if (pdfByteList.length < 2) {
      throw ArgumentError('At least two PDFs are required to merge.');
    }
    if (pageSelections != null && pageSelections.length != pdfByteList.length) {
      throw ArgumentError(
        'Page selections must match the number of selected PDFs.',
      );
    }

    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final selectedPages = <PdfRenderedPage>[];

    for (int i = 0; i < pdfByteList.length; i++) {
      final bytes = _safeBytes(pdfByteList[i]);
      if (bytes.isEmpty) {
        throw FormatException('Document ${i + 1} is empty.');
      }
      final selection = pageSelections?[i];
      // Skip rasterising documents that the user explicitly excluded.
      if (selection != null && selection.isEmpty) {
        onProgress?.call((i + 1) / (pdfByteList.length + 1));
        continue;
      }

      final rendered = await rasterize(bytes, scale: 2.0);
      if (rendered.isEmpty) {
        throw FormatException('Document ${i + 1} contains no pages.');
      }

      if (selection == null) {
        selectedPages.addAll(rendered);
      } else {
        final seen = <int>{};
        for (final pageNumber in selection) {
          if (pageNumber < 1 || pageNumber > rendered.length) {
            throw RangeError.range(
              pageNumber,
              1,
              rendered.length,
              'pages for document ${i + 1}',
            );
          }
          if (seen.add(pageNumber)) {
            selectedPages.add(rendered[pageNumber - 1]);
          }
        }
      }
      onProgress?.call((i + 1) / (pdfByteList.length + 1));
    }

    if (selectedPages.isEmpty) {
      throw ArgumentError('Select at least one page to merge.');
    }

    final merged = await _buildPdfFromRendered(selectedPages);
    onProgress?.call(1.0);
    return merged;
  }

  // ───────────────────────────────── SPLIT ─────────────────────────────────

  /// Reads the bookmark / outline entries of a PDF without requiring a native
  /// renderer. Used by the "Split by bookmarks" mode.
  static List<({String title, int pageNumber})> outlineBookmarks(
    Uint8List bytes, {
    int? totalPages,
  }) {
    try {
      final parsed = PdfTextExtractor.parse(bytes);
      final maxPage = totalPages ?? parsed.pageCount;
      if (maxPage < 1) return const [];
      final points = <({String title, int pageNumber})>[];
      for (final entry in parsed.outlineTitles) {
        if (entry.pageNumber < 1) continue;
        points.add((
          title: entry.title.trim().isEmpty ? 'Bookmark' : entry.title.trim(),
          pageNumber: entry.pageNumber.clamp(1, maxPage),
        ));
      }
      return points;
    } catch (_) {
      return const [];
    }
  }

  static String _safeFileLabel(String title) {
    final cleaned = title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'Bookmark';
    return cleaned.length > 36 ? cleaned.substring(0, 36).trim() : cleaned;
  }

  /// Splits a PDF according to the chosen [SplitMode].
  ///
  /// - [SplitMode.everyPage] → one single-page PDF per page.
  /// - [SplitMode.pageRanges] → one PDF per comma-separated range.
  /// - [SplitMode.equalGroups] → chunks of [groupSize] pages.
  /// - [SplitMode.extractPages] → selected pages combined into one PDF, or one
  ///   file per page when [separateExtracted] is true.
  /// - [SplitMode.bookmarks] → one PDF per bookmark section (using
  ///   [bookmarkPoints] when provided, otherwise the PDF outline).
  static Future<List<SplitResultItem>> splitPdf({
    required Uint8List bytes,
    required SplitMode mode,
    String? pageRanges,
    int? groupSize,
    List<int>? pagesToExtract,
    bool separateExtracted = false,
    List<({String title, int pageNumber})>? bookmarkPoints,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final pages = await rasterize(bytes, scale: 2.0);
    final totalPages = pages.length;
    if (totalPages < 1) {
      throw const FormatException('The selected PDF contains no pages.');
    }

    PdfRenderedPage pageAt(int pageNumber) => pages[pageNumber - 1];

    Future<SplitResultItem> makePart(
      String title,
      List<int> pageNumbers,
    ) async {
      final partBytes = await _buildPdfFromRendered(
        pageNumbers.map(pageAt).toList(),
      );
      return SplitResultItem(
        title: title,
        bytes: partBytes,
        pageCount: pageNumbers.length,
      );
    }

    final results = <SplitResultItem>[];

    switch (mode) {
      case SplitMode.everyPage:
        for (int p = 1; p <= totalPages; p++) {
          results.add(await makePart('Page_$p.pdf', [p]));
          onProgress?.call(p / totalPages);
        }
      case SplitMode.equalGroups:
        if (groupSize == null || groupSize < 1) {
          throw ArgumentError.value(
            groupSize,
            'groupSize',
            'Pages per file must be greater than zero.',
          );
        }
        int currentGroup = 1;
        for (int start = 1; start <= totalPages; start += groupSize) {
          final end = math.min(start + groupSize - 1, totalPages);
          final groupPages = [for (int p = start; p <= end; p++) p];
          results.add(
            await makePart(
              'Part_${currentGroup}_pages_${start}_to_$end.pdf',
              groupPages,
            ),
          );
          currentGroup++;
          onProgress?.call(end / totalPages);
        }
      case SplitMode.pageRanges:
        final ranges = parsePageRangeString(pageRanges ?? '', totalPages);
        if (ranges.isEmpty) {
          throw ArgumentError(
            'Enter at least one valid page range (for example 1-3, 4-6).',
          );
        }
        int part = 1;
        for (final rangeList in ranges) {
          if (rangeList.isEmpty) continue;
          results.add(
            await makePart(
              'Range_${part}_pages_${rangeList.first}-${rangeList.last}.pdf',
              rangeList,
            ),
          );
          part++;
          onProgress?.call(part / (ranges.length + 1));
        }
      case SplitMode.extractPages:
        if (pagesToExtract == null || pagesToExtract.isEmpty) {
          throw ArgumentError(
            'At least one page must be selected for extraction.',
          );
        }
        final selected = <int>[];
        final seen = <int>{};
        for (final p in pagesToExtract) {
          if (p < 1 || p > totalPages) {
            throw RangeError.range(p, 1, totalPages, 'pagesToExtract');
          }
          if (seen.add(p)) selected.add(p);
        }
        if (separateExtracted) {
          for (int i = 0; i < selected.length; i++) {
            results.add(
              await makePart('Extracted_Page_${selected[i]}.pdf', [
                selected[i],
              ]),
            );
            onProgress?.call((i + 1) / selected.length);
          }
        } else {
          results.add(await makePart('Extracted_Pages.pdf', selected));
          onProgress?.call(1.0);
        }
      case SplitMode.bookmarks:
        final points =
            bookmarkPoints ?? outlineBookmarks(bytes, totalPages: totalPages);
        if (points.isEmpty) {
          throw const FormatException(
            'No bookmarks or table of contents were found in this PDF. '
            'Add bookmarks in the reader or use page ranges instead.',
          );
        }
        final clean = <({String title, int pageNumber})>[];
        final usedPages = <int>{};
        for (final point in points) {
          final page = point.pageNumber.clamp(1, totalPages);
          if (usedPages.add(page)) {
            clean.add((title: point.title, pageNumber: page));
          }
        }
        clean.sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
        int part = 1;
        final firstPage = clean.first.pageNumber;
        if (firstPage > 1) {
          results.add(
            await makePart(
              'Part_${part}_Front_Matter_pages_1-${firstPage - 1}.pdf',
              [for (int p = 1; p < firstPage; p++) p],
            ),
          );
          part++;
        }
        for (int i = 0; i < clean.length; i++) {
          final start = clean[i].pageNumber;
          final end = i + 1 < clean.length
              ? clean[i + 1].pageNumber - 1
              : totalPages;
          if (end < start) continue;
          final label = _safeFileLabel(clean[i].title);
          results.add(
            await makePart('Part_${part}_${label}_pages_$start-$end.pdf', [
              for (int p = start; p <= end; p++) p,
            ]),
          );
          part++;
          onProgress?.call((i + 1) / clean.length);
        }
    }

    return results;
  }

  // ───────────────────────────── ROTATE / REORDER ─────────────────────────────

  /// Rotates [targetPages] (or all pages when null) by a multiple of 90°.
  static Future<Uint8List> rotatePdf({
    required Uint8List bytes,
    required int rotationDegrees,
    List<int>? targetPages,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    if (rotationDegrees % 90 != 0) {
      throw ArgumentError.value(
        rotationDegrees,
        'rotationDegrees',
        'Must be a multiple of 90.',
      );
    }
    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final pages = await rasterize(bytes, scale: 2.0);
    final totalPages = pages.length;
    if (totalPages < 1) {
      throw const FormatException('The selected PDF contains no pages.');
    }
    if (targetPages != null &&
        targetPages.any((page) => page < 1 || page > totalPages)) {
      throw RangeError('A selected page is outside 1-$totalPages.');
    }

    final normalized = ((rotationDegrees % 360) + 360) % 360;
    final doc = pw.Document();
    for (final page in pages) {
      final shouldRotate =
          normalized != 0 &&
          (targetPages == null || targetPages.contains(page.pageNumber));
      if (!shouldRotate) {
        doc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(pw.MemoryImage(page.bytes), fit: pw.BoxFit.fill),
            ),
          ),
        );
      } else {
        final swap = normalized == 90 || normalized == 270;
        final outW = swap ? page.height : page.width;
        final outH = swap ? page.width : page.height;
        final radians = normalized * math.pi / 180.0;
        doc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(outW, outH),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Center(
              child: pw.Transform.rotateBox(
                angle: radians,
                child: pw.Image(
                  pw.MemoryImage(page.bytes),
                  width: page.width,
                  height: page.height,
                  fit: pw.BoxFit.fill,
                ),
              ),
            ),
          ),
        );
      }
      onProgress?.call(page.pageNumber / totalPages);
    }
    return doc.save();
  }

  /// Rearranges pages according to [newPageOrder] (1-indexed, e.g. [3, 1, 2]).
  static Future<Uint8List> reorderPages({
    required Uint8List bytes,
    required List<int> newPageOrder,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final pages = await rasterize(bytes, scale: 2.0);
    final totalPages = pages.length;
    if (totalPages < 1) {
      throw const FormatException('The selected PDF contains no pages.');
    }
    if (newPageOrder.isEmpty) {
      throw ArgumentError('At least one page must be included in the output.');
    }
    if (newPageOrder.any((page) => page < 1 || page > totalPages)) {
      throw RangeError('A selected page is outside 1-$totalPages.');
    }
    final ordered = <PdfRenderedPage>[];
    for (int i = 0; i < newPageOrder.length; i++) {
      ordered.add(pages[newPageOrder[i] - 1]);
      onProgress?.call((i + 1) / newPageOrder.length);
    }
    return _buildPdfFromRendered(ordered);
  }

  /// Reorders/duplicates/deletes pages AND applies per-page rotation degrees.
  static Future<Uint8List> reorderAndRotatePages({
    required Uint8List bytes,
    required List<({int originalPageNumber, int rotationDegrees})> pageSpecs,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final pages = await rasterize(bytes, scale: 2.0);
    final totalPages = pages.length;
    if (totalPages < 1) {
      throw const FormatException('The selected PDF contains no pages.');
    }
    if (pageSpecs.isEmpty) {
      throw ArgumentError('At least one page must be included in the output.');
    }
    final doc = pw.Document();
    for (int i = 0; i < pageSpecs.length; i++) {
      final spec = pageSpecs[i];
      if (spec.originalPageNumber < 1 || spec.originalPageNumber > totalPages) {
        throw RangeError.range(
          spec.originalPageNumber,
          1,
          totalPages,
          'originalPageNumber',
        );
      }
      final page = pages[spec.originalPageNumber - 1];
      final normalized = ((spec.rotationDegrees % 360) + 360) % 360;
      if (normalized == 0) {
        doc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(pw.MemoryImage(page.bytes), fit: pw.BoxFit.fill),
            ),
          ),
        );
      } else {
        final swap = normalized == 90 || normalized == 270;
        final outW = swap ? page.height : page.width;
        final outH = swap ? page.width : page.height;
        final radians = normalized * math.pi / 180.0;
        doc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(outW, outH),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Center(
              child: pw.Transform.rotateBox(
                angle: radians,
                child: pw.Image(
                  pw.MemoryImage(page.bytes),
                  width: page.width,
                  height: page.height,
                  fit: pw.BoxFit.fill,
                ),
              ),
            ),
          ),
        );
      }
      onProgress?.call((i + 1) / pageSpecs.length);
    }
    return doc.save();
  }

  /// Deletes specific pages from the PDF (1-indexed).
  static Future<Uint8List> deletePages({
    required Uint8List bytes,
    required List<int> pagesToDelete,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final pages = await rasterize(bytes, scale: 2.0);
    final totalPages = pages.length;
    final keepPages = <int>[];
    for (int p = 1; p <= totalPages; p++) {
      if (!pagesToDelete.contains(p)) keepPages.add(p);
    }
    if (keepPages.isEmpty) {
      throw ArgumentError('Cannot delete every page from the document.');
    }
    return reorderPages(
      bytes: bytes,
      newPageOrder: keepPages,
      rasterizer: (_, {required double scale}) async => pages,
      onProgress: onProgress,
    );
  }

  /// Extracts specified pages into a new PDF (1-indexed).
  static Future<Uint8List> extractPages({
    required Uint8List bytes,
    required List<int> pagesToExtract,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    return reorderPages(
      bytes: bytes,
      newPageOrder: pagesToExtract,
      rasterizer: rasterizer,
      onProgress: onProgress,
    );
  }

  /// Reverses the page order of a PDF.
  static Future<Uint8List> reversePages({
    required Uint8List bytes,
    PdfRasterizer? rasterizer,
    void Function(double progress)? onProgress,
  }) async {
    final rasterize = rasterizer ?? rasterizeWithPdfx;
    final pages = await rasterize(bytes, scale: 2.0);
    final reversed = List.generate(pages.length, (i) => pages.length - i);
    return reorderPages(
      bytes: bytes,
      newPageOrder: reversed,
      rasterizer: (_, {required double scale}) async => pages,
      onProgress: onProgress,
    );
  }

  // ───────────────────────────────── PARSING ─────────────────────────────────

  /// Parses range strings such as "1-3, 5, 7-10" into separate groups.
  /// Each comma/semicolon separated token becomes its own group (and therefore
  /// its own split output file).
  static List<List<int>> parsePageRangeString(String input, int maxPages) {
    final List<List<int>> result = [];
    if (maxPages < 1) return result;
    final parts = input.split(RegExp(r'[,;]'));

    for (final rawPart in parts) {
      final part = rawPart.trim();
      if (part.isEmpty) continue;

      if (part.contains('-')) {
        final sub = part.split('-');
        if (sub.length == 2) {
          final start = int.tryParse(sub[0].trim());
          final end = int.tryParse(sub[1].trim());
          if (start != null && end != null) {
            final realStart = start.clamp(1, maxPages);
            final realEnd = end.clamp(1, maxPages);
            if (realStart <= realEnd) {
              result.add(
                List.generate(realEnd - realStart + 1, (i) => realStart + i),
              );
            }
          }
        }
      } else {
        final single = int.tryParse(part);
        if (single != null && single >= 1 && single <= maxPages) {
          result.add([single]);
        }
      }
    }

    return result;
  }

  /// Parses a flat list of pages such as "1, 3, 5-7" into an ordered, unique
  /// list of 1-based page numbers (used for merging selected pages and for
  /// extracting pages).
  static List<int> parsePageList(String input, int maxPages) {
    final result = <int>[];
    if (maxPages < 1) return result;
    final seen = <int>{};
    final tokens = input.split(RegExp(r'[,;\s]+'));
    for (final raw in tokens) {
      final part = raw.trim();
      if (part.isEmpty) continue;
      if (part.contains('-')) {
        final sub = part.split('-');
        if (sub.length != 2) continue;
        final a = int.tryParse(sub[0].trim());
        final b = int.tryParse(sub[1].trim());
        if (a == null || b == null) continue;
        final start = math.max(1, math.min(a, b));
        final end = math.min(maxPages, math.max(a, b));
        for (int p = start; p <= end; p++) {
          if (seen.add(p)) result.add(p);
        }
      } else {
        final n = int.tryParse(part);
        if (n != null && n >= 1 && n <= maxPages && seen.add(n)) {
          result.add(n);
        }
      }
    }
    return result;
  }
}
