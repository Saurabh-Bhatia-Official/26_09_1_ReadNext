import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';

class PdfParsedMetadata {
  const PdfParsedMetadata({
    required this.pageCount,
    required this.isEncrypted,
    required this.pageTexts,
    required this.outlineTitles,
  });

  final int pageCount;
  final bool isEncrypted;
  final List<({String title, int pageNumber})> outlineTitles;
  final List<String> pageTexts;

  String get fullText => pageTexts.where((t) => t.trim().isNotEmpty).join('\n\n');
}

/// Pure-Dart PDF metadata, outline, and text stream extractor.
/// Works offline on every platform (Windows, Web, Android, iOS, macOS, Linux) without C toolchains.
class PdfTextExtractor {
  PdfTextExtractor._();

  static final _streamRegex = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
  static final _pageObjRegex = RegExp(r'/Type\s*/Page\b(?!s)');
  static final _outlineTitleRegex = RegExp(r'/Title\s*\(([^()\\]*(?:\\.[^()\\]*)*)\)');

  static PdfParsedMetadata parse(Uint8List bytes) {
    final rawLatin = latin1.decode(bytes, allowInvalid: true);
    final isEncrypted = rawLatin.contains('/Encrypt');
    final pageMatches = _pageObjRegex.allMatches(rawLatin).length;
    final pageCount = pageMatches > 0 ? pageMatches : 1;

    // Extract outline/TOC titles if present
    final outlines = <({String title, int pageNumber})>[];
    int outlineIdx = 1;
    for (final m in _outlineTitleRegex.allMatches(rawLatin)) {
      final title = _unescapePdfString(m.group(1) ?? '').trim();
      if (title.isNotEmpty) {
        outlines.add((title: title, pageNumber: outlineIdx.clamp(1, pageCount)));
        outlineIdx++;
      }
    }

    // Extract text from streams (decompressing FlateDecode where applicable)
    final streamTexts = <String>[];
    for (final match in _streamRegex.allMatches(rawLatin)) {
      final start = match.start + (rawLatin.substring(match.start).indexOf('\n') + 1);
      final endRaw = match.end - 'endstream'.length;
      if (endRaw <= start || endRaw > bytes.length) continue;

      var end = endRaw;
      while (end > start && (bytes[end - 1] == 0x0A || bytes[end - 1] == 0x0D)) {
        end--;
      }
      final chunk = bytes.sublist(start, end);
      String decodedStream = '';
      try {
        final inflated = ZLibDecoder().decodeBytes(chunk);
        decodedStream = latin1.decode(inflated, allowInvalid: true);
      } catch (_) {
        decodedStream = latin1.decode(chunk, allowInvalid: true);
      }

      if (decodedStream.contains('BT') && (decodedStream.contains('Tj') || decodedStream.contains('TJ'))) {
        final extracted = _extractTextOperators(decodedStream);
        if (extracted.trim().isNotEmpty) {
          streamTexts.add(extracted.trim());
        }
      }
    }

    // Map extracted text streams to pageCount buckets
    final pageTexts = List<String>.filled(pageCount, '');
    if (streamTexts.isNotEmpty) {
      for (int i = 0; i < streamTexts.length; i++) {
        final targetIdx = i < pageCount ? i : pageCount - 1;
        pageTexts[targetIdx] = pageTexts[targetIdx].isEmpty
            ? streamTexts[i]
            : '${pageTexts[targetIdx]}\n${streamTexts[i]}';
      }
    }

    return PdfParsedMetadata(
      pageCount: pageCount,
      isEncrypted: isEncrypted,
      pageTexts: pageTexts,
      outlineTitles: outlines,
    );
  }

  static String _extractTextOperators(String content) {
    final sb = StringBuffer();
    final btEt = RegExp(r'BT([\s\S]*?)ET');
    final tjSingle = RegExp(r'\(([^()\\]*(?:\\.[^()\\]*)*)\)\s*Tj');
    final tjArray = RegExp(r'\[(.*?)\]\s*TJ', dotAll: true);
    final parenInArray = RegExp(r'\(([^()\\]*(?:\\.[^()\\]*)*)\)');

    for (final block in btEt.allMatches(content)) {
      final inner = block.group(1) ?? '';
      final lineMatches = <_PositionedText>[];

      for (final m in tjSingle.allMatches(inner)) {
        lineMatches.add(_PositionedText(m.start, _unescapePdfString(m.group(1) ?? '')));
      }
      for (final m in tjArray.allMatches(inner)) {
        final arrBody = m.group(1) ?? '';
        final joined = parenInArray.allMatches(arrBody).map((p) => _unescapePdfString(p.group(1) ?? '')).join();
        lineMatches.add(_PositionedText(m.start, joined));
      }

      lineMatches.sort((a, b) => a.offset.compareTo(b.offset));
      for (final item in lineMatches) {
        if (item.text.isNotEmpty) {
          sb.write(item.text);
          sb.write(' ');
        }
      }
    }
    return sb.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _unescapePdfString(String s) {
    return s
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', '')
        .replaceAll(r'\t', ' ')
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(r'\\', '\\');
  }
}

class _PositionedText {
  _PositionedText(this.offset, this.text);
  final int offset;
  final String text;
}
