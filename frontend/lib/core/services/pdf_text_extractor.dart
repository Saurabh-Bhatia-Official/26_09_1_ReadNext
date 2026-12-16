import 'dart:convert';
import 'dart:math' as math;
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
  final List<({String title, int pageNumber, int level})> outlineTitles;
  final List<String> pageTexts;

  String get fullText =>
      pageTexts.where((text) => text.trim().isNotEmpty).join('\n\n');
}

/// Extracts page text and outline destinations from local PDF object and stream data.
class PdfTextExtractor {
  PdfTextExtractor._();

  static final _objectRegex = RegExp(r'(\d+)\s+\d+\s+obj\b([\s\S]*?)\bendobj');
  static final _pageRegex = RegExp(r'/Type\s*/Page\b(?!s)');
  static final _referenceRegex = RegExp(r'(\d+)\s+\d+\s+R');

  static PdfParsedMetadata parse(Uint8List bytes) {
    final source = latin1.decode(bytes, allowInvalid: true);
    final objects = <int, String>{};
    for (final match in _objectRegex.allMatches(source)) {
      objects[int.parse(match.group(1)!)] = match.group(2) ?? '';
    }
    for (final object in objects.entries.toList()) {
      if (!RegExp(r'/Type\s*/ObjStm\b').hasMatch(object.value)) continue;
      final decoded = _decodedStream(object.value);
      if (decoded == null) continue;
      final count = int.tryParse(
        RegExp(r'/N\s+(\d+)').firstMatch(object.value)?.group(1) ?? '',
      );
      final first = int.tryParse(
        RegExp(r'/First\s+(\d+)').firstMatch(object.value)?.group(1) ?? '',
      );
      if (count == null || first == null) continue;
      final header = decoded
          .substring(0, math.min(first, decoded.length))
          .trim()
          .split(RegExp(r'\s+'));
      if (header.length < count * 2) continue;
      for (var index = 0; index < count; index++) {
        final objectId = int.tryParse(header[index * 2]);
        final offset = int.tryParse(header[index * 2 + 1]);
        if (objectId == null || offset == null) continue;
        final start = first + offset;
        final end = index + 1 == count
            ? decoded.length
            : first +
                  (int.tryParse(header[(index + 1) * 2 + 1]) ??
                      (decoded.length - first));
        if (start >= 0 && end >= start && end <= decoded.length) {
          objects[objectId] = decoded.substring(start, end);
        }
      }
    }

    final pageRefs = _pageOrder(objects);
    final pageCount = pageRefs.isEmpty ? 1 : pageRefs.length;
    final pageTexts = List<String>.filled(pageCount, '');
    for (var index = 0; index < pageRefs.length; index++) {
      final pageObject = objects[pageRefs[index]];
      if (pageObject == null) continue;
      final contentsMatch = RegExp(
        r'/Contents\s*(?:\[(.*?)\]|(\d+\s+\d+\s+R))',
        dotAll: true,
      ).firstMatch(pageObject);
      if (contentsMatch == null) continue;
      final contents = contentsMatch.group(1) ?? contentsMatch.group(2) ?? '';
      final fontMaps = _fontMapsForPage(pageObject, objects);
      final streams = <String>[];
      for (final ref in _referenceRegex.allMatches(contents)) {
        final stream = objects[int.parse(ref.group(1)!)];
        if (stream == null) continue;
        final text = _textFromStream(stream, fontMaps);
        if (text.isNotEmpty) streams.add(text);
      }
      pageTexts[index] = streams.join(' ').trim();
    }

    final outlines = _readOutlines(objects, pageRefs);
    return PdfParsedMetadata(
      pageCount: pageCount,
      isEncrypted: source.contains('/Encrypt'),
      pageTexts: pageTexts,
      outlineTitles: outlines,
    );
  }

  static List<int> _pageOrder(Map<int, String> objects) {
    final catalogs = objects.entries
        .where((entry) => RegExp(r'/Type\s*/Catalog\b').hasMatch(entry.value))
        .toList();
    final catalog = catalogs.isEmpty ? null : catalogs.first;
    final pagesRef = catalog == null
        ? null
        : RegExp(
            r'/Pages\s+(\d+)\s+\d+\s+R',
          ).firstMatch(catalog.value)?.group(1);
    if (pagesRef != null) {
      final ordered = <int>[];
      final visited = <int>{};
      void visit(int objectId) {
        if (!visited.add(objectId)) return;
        final body = objects[objectId];
        if (body == null) return;
        if (_pageRegex.hasMatch(body)) {
          ordered.add(objectId);
          return;
        }
        final kids = RegExp(
          r'/Kids\s*\[(.*?)\]',
          dotAll: true,
        ).firstMatch(body)?.group(1);
        if (kids == null) return;
        for (final ref in _referenceRegex.allMatches(kids)) {
          visit(int.parse(ref.group(1)!));
        }
      }

      visit(int.parse(pagesRef));
      if (ordered.isNotEmpty) return ordered;
    }
    return objects.entries
        .where((entry) => _pageRegex.hasMatch(entry.value))
        .map((entry) => entry.key)
        .toList();
  }

  static List<({String title, int pageNumber, int level})> _readOutlines(
    Map<int, String> objects,
    List<int> pages,
  ) {
    final result = <({String title, int pageNumber, int level})>[];
    final catalogs = objects.entries
        .where((entry) => RegExp(r'/Type\s*/Catalog\b').hasMatch(entry.value))
        .toList();
    final catalog = catalogs.isEmpty ? null : catalogs.first;
    final rootRef = catalog == null
        ? null
        : RegExp(
            r'/Outlines\s+(\d+)\s+\d+\s+R',
          ).firstMatch(catalog.value)?.group(1);
    if (rootRef == null) return result;
    final root = objects[int.parse(rootRef)];
    final firstRef = root == null
        ? null
        : RegExp(r'/First\s+(\d+)\s+\d+\s+R').firstMatch(root)?.group(1);
    if (firstRef == null) return result;

    final pageIndex = <int, int>{
      for (var index = 0; index < pages.length; index++)
        pages[index]: index + 1,
    };
    final visited = <int>{};
    void walk(int first, int level) {
      var current = first;
      while (visited.add(current)) {
        final body = objects[current];
        if (body == null) return;
        final titleMatch = RegExp(
          r'/Title\s*\(((?:\\.|[^\\)])*)\)',
          dotAll: true,
        ).firstMatch(body);
        final title = titleMatch == null
            ? ''
            : _unescapePdfString(titleMatch.group(1)!).trim();
        final destinationStart = RegExp(r'/(?:Dest|D)\s*').firstMatch(body);
        var pageNumber = 1;
        if (destinationStart != null) {
          final destination = body.substring(destinationStart.end);
          final pageRef = _referenceRegex.firstMatch(destination);
          if (pageRef != null) {
            pageNumber = pageIndex[int.parse(pageRef.group(1)!)] ?? 1;
          }
        }
        if (title.isNotEmpty) {
          result.add((
            title: title,
            pageNumber: pageNumber.clamp(1, pages.isEmpty ? 1 : pages.length),
            level: level,
          ));
        }
        final child = RegExp(
          r'/First\s+(\d+)\s+\d+\s+R',
        ).firstMatch(body)?.group(1);
        if (child != null) walk(int.parse(child), level + 1);
        final next = RegExp(
          r'/Next\s+(\d+)\s+\d+\s+R',
        ).firstMatch(body)?.group(1);
        if (next == null) return;
        current = int.parse(next);
      }
    }

    walk(int.parse(firstRef), 0);
    return result;
  }

  static String _textFromStream(
    String object, [
    Map<String, Map<String, String>> fontMaps = const {},
  ]) {
    return _textFromStreamWithFonts(object, fontMaps);
  }

  static String _textFromStreamWithFonts(
    String object,
    Map<String, Map<String, String>> fontMaps,
  ) {
    final decoded = _decodedStream(object);
    if (decoded == null) return '';
    return _extractTextOperators(decoded, fontMaps);
  }

  static String? _decodedStream(String object) {
    final streamStart = RegExp(r'\bstream\r?\n').firstMatch(object);
    if (streamStart == null) return null;
    final end = object.lastIndexOf('endstream');
    if (end <= streamStart.end) return null;
    var streamText = object.substring(streamStart.end, end);
    streamText = streamText.replaceFirst(RegExp(r'[\r\n]+$'), '');
    final raw = Uint8List.fromList(
      streamText.codeUnits.map((unit) => unit & 0xFF).toList(),
    );
    if (object.substring(0, streamStart.start).contains('/FlateDecode')) {
      try {
        return latin1.decode(
          ZLibDecoder().decodeBytes(raw),
          allowInvalid: true,
        );
      } catch (_) {
        return null;
      }
    }
    return latin1.decode(raw, allowInvalid: true);
  }

  static Map<String, Map<String, String>> _fontMapsForPage(
    String page,
    Map<int, String> objects,
  ) {
    final resourceSources = <String>[];
    final visited = <int>{};
    var pageSource = page;
    while (true) {
      final resourcesRef = RegExp(
        r'/Resources\s+(\d+)\s+\d+\s+R',
      ).firstMatch(pageSource)?.group(1);
      if (resourcesRef != null) {
        resourceSources.add(objects[int.parse(resourcesRef)] ?? '');
      } else {
        final resourcesStart = RegExp(
          r'/Resources\s*<<',
        ).firstMatch(pageSource);
        if (resourcesStart != null) {
          resourceSources.add(pageSource.substring(resourcesStart.start));
        }
      }

      final parentRef = RegExp(
        r'/Parent\s+(\d+)\s+\d+\s+R',
      ).firstMatch(pageSource)?.group(1);
      if (parentRef == null) break;
      final parentId = int.parse(parentRef);
      if (!visited.add(parentId)) break;
      pageSource = objects[parentId] ?? '';
    }

    final fontMaps = <String, Map<String, String>>{};
    for (final source in resourceSources) {
      final fontRef = RegExp(
        r'/Font\s+(\d+)\s+\d+\s+R',
      ).firstMatch(source)?.group(1);
      final fontDictionary = fontRef == null
          ? RegExp(
                  r'/Font\s*<<(.*?)>>',
                  dotAll: true,
                ).firstMatch(source)?.group(1) ??
                ''
          : objects[int.parse(fontRef)] ?? '';
      for (final entry in RegExp(
        r'/([^\s/]+)\s+(\d+)\s+\d+\s+R',
      ).allMatches(fontDictionary)) {
        final fontObject = objects[int.parse(entry.group(2)!)];
        final cmapRef = fontObject == null
            ? null
            : RegExp(
                r'/ToUnicode\s+(\d+)\s+\d+\s+R',
              ).firstMatch(fontObject)?.group(1);
        if (cmapRef == null) continue;
        final cmap = _decodedStream(objects[int.parse(cmapRef)] ?? '');
        if (cmap != null) fontMaps[entry.group(1)!] = _parseCMap(cmap);
      }
    }
    return fontMaps;
  }

  static Map<String, String> _parseCMap(String cmap) {
    final result = <String, String>{};
    final pairs = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>');
    final range = RegExp(
      r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>',
    );
    for (final block in RegExp(
      r'beginbfchar([\s\S]*?)endbfchar',
    ).allMatches(cmap)) {
      for (final pair in pairs.allMatches(block.group(1)!)) {
        result[pair.group(1)!.toUpperCase()] = _unicodeFromHex(pair.group(2)!);
      }
    }
    for (final block in RegExp(
      r'beginbfrange([\s\S]*?)endbfrange',
    ).allMatches(cmap)) {
      final arrayRanges = RegExp(
        r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*\[([^\]]*)\]',
      );
      for (final match in arrayRanges.allMatches(block.group(1)!)) {
        final start = int.parse(match.group(1)!, radix: 16);
        final width = match.group(1)!.length;
        final targets = RegExp(r'<([0-9A-Fa-f]+)>').allMatches(match.group(3)!);
        var code = start;
        for (final target in targets) {
          result[code.toRadixString(16).padLeft(width, '0').toUpperCase()] =
              _unicodeFromHex(target.group(1)!);
          code++;
        }
      }
      for (final match in range.allMatches(block.group(1)!)) {
        final start = int.parse(match.group(1)!, radix: 16);
        final end = int.parse(match.group(2)!, radix: 16);
        final target = int.parse(match.group(3)!, radix: 16);
        final sourceWidth = match.group(1)!.length;
        for (var code = start; code <= end && code - start < 4096; code++) {
          final source = code
              .toRadixString(16)
              .padLeft(sourceWidth, '0')
              .toUpperCase();
          final destination = (target + code - start).toRadixString(16);
          result[source] = _unicodeFromHex(
            destination.padLeft(match.group(3)!.length, '0'),
          );
        }
      }
    }
    return result;
  }

  static String _unicodeFromHex(String value) {
    final clean = value.toUpperCase();
    final bytes = <int>[];
    for (var index = 0; index + 1 < clean.length; index += 2) {
      bytes.add(int.parse(clean.substring(index, index + 2), radix: 16));
    }
    if (bytes.length.isOdd) return '';
    return String.fromCharCodes([
      for (var index = 0; index < bytes.length; index += 2)
        (bytes[index] << 8) | bytes[index + 1],
    ]);
  }

  static String _extractTextOperators(
    String content, [
    Map<String, Map<String, String>> fontMaps = const {},
  ]) {
    final output = StringBuffer();
    final literalTj = RegExp(r'''\(((?:\\.|[^\\)])*)\)\s*(?:Tj|['"])''');
    final hexTj = RegExp(r'''<([0-9A-Fa-f\s]+)>\s*(?:Tj|['"])''');
    final arrayTj = RegExp(r'\[(.*?)\]\s*TJ', dotAll: true);
    final arrayString = RegExp(r'\(((?:\\.|[^\\)])*)\)|<([0-9A-Fa-f\s]+)>');

    for (final inner in _textBlocks(content)) {
      final textTokens = <({int offset, String text})>[];
      String? fontAt(int offset) {
        String? selected;
        for (final match in RegExp(
          r'/([^\s/]+)\s+[\d.]+\s+Tf',
        ).allMatches(inner)) {
          if (match.start >= offset) break;
          selected = match.group(1);
        }
        return selected;
      }

      for (final match in literalTj.allMatches(inner)) {
        textTokens.add((
          offset: match.start,
          text: _unescapePdfString(match.group(1)!),
        ));
      }
      for (final match in hexTj.allMatches(inner)) {
        textTokens.add((
          offset: match.start,
          text: _decodeHexText(match.group(1)!, fontMaps[fontAt(match.start)]),
        ));
      }
      for (final match in arrayTj.allMatches(inner)) {
        final cmap = fontMaps[fontAt(match.start)];
        final parts = arrayString.allMatches(match.group(1) ?? '').map((part) {
          final literal = part.group(1);
          return literal == null
              ? _decodeHexText(part.group(2)!, cmap)
              : _unescapePdfString(literal);
        }).join();
        textTokens.add((offset: match.start, text: parts));
      }
      textTokens.sort((a, b) => a.offset.compareTo(b.offset));
      for (final token in textTokens) {
        if (token.text.isNotEmpty) {
          output
            ..write(token.text)
            ..write(' ');
        }
      }
    }
    return output.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static List<String> _textBlocks(String content) {
    final blocks = <String>[];
    var index = 0;
    int? blockStart;
    while (index < content.length) {
      final code = content.codeUnitAt(index);
      if (code == 0x25) {
        while (index < content.length &&
            content.codeUnitAt(index) != 0x0A &&
            content.codeUnitAt(index) != 0x0D) {
          index++;
        }
        continue;
      }
      if (code == 0x28) {
        var depth = 1;
        index++;
        while (index < content.length && depth > 0) {
          final stringCode = content.codeUnitAt(index);
          if (stringCode == 0x5C) {
            index += 2;
          } else {
            if (stringCode == 0x28) depth++;
            if (stringCode == 0x29) depth--;
            index++;
          }
        }
        continue;
      }
      if (code == 0x3C) {
        if (index + 1 < content.length &&
            content.codeUnitAt(index + 1) == 0x3C) {
          index += 2;
        } else {
          index++;
          while (index < content.length && content.codeUnitAt(index) != 0x3E) {
            index++;
          }
          if (index < content.length) index++;
        }
        continue;
      }
      if (code == 0x2F) {
        index++;
        while (index < content.length &&
            !_isPdfTokenDelimiter(content.codeUnitAt(index))) {
          index++;
        }
        continue;
      }
      if (_isPdfTokenDelimiter(code)) {
        index++;
        continue;
      }

      final tokenStart = index;
      while (index < content.length &&
          !_isPdfTokenDelimiter(content.codeUnitAt(index))) {
        index++;
      }
      final token = content.substring(tokenStart, index);
      if (token == 'BT') {
        blockStart = index;
      } else if (token == 'ET' && blockStart != null) {
        blocks.add(content.substring(blockStart, tokenStart));
        blockStart = null;
      }
    }
    return blocks;
  }

  static bool _isPdfTokenDelimiter(int code) =>
      code <= 0x20 ||
      code == 0x28 ||
      code == 0x29 ||
      code == 0x3C ||
      code == 0x3E ||
      code == 0x5B ||
      code == 0x5D ||
      code == 0x7B ||
      code == 0x7D ||
      code == 0x2F ||
      code == 0x25;

  static String _decodeHexText(String hex, [Map<String, String>? cmap]) {
    final clean = hex.replaceAll(RegExp(r'\s'), '');
    if (clean.length.isOdd) return '';
    if (cmap != null && cmap.isNotEmpty) {
      final widths = cmap.keys.map((key) => key.length).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
      final decoded = StringBuffer();
      var index = 0;
      while (index < clean.length) {
        int? width;
        for (final candidate in widths) {
          if (index + candidate <= clean.length &&
              cmap.containsKey(
                clean.substring(index, index + candidate).toUpperCase(),
              )) {
            width = candidate;
            break;
          }
        }
        if (width == null) {
          index += math.min(2, clean.length - index);
        } else {
          decoded.write(
            cmap[clean.substring(index, index + width).toUpperCase()],
          );
          index += width;
        }
      }
      return decoded.toString();
    }
    final bytes = <int>[];
    for (var index = 0; index < clean.length; index += 2) {
      bytes.add(int.parse(clean.substring(index, index + 2), radix: 16));
    }
    return _decodePdfBytes(bytes);
  }

  static String _unescapePdfString(String value) {
    final bytes = <int>[];
    for (var index = 0; index < value.length; index++) {
      final code = value.codeUnitAt(index);
      if (code != 0x5C || index + 1 >= value.length) {
        bytes.add(code & 0xFF);
        continue;
      }
      final next = value[++index];
      switch (next) {
        case 'n':
          bytes.add(0x0A);
        case 'r':
          bytes.add(0x0D);
        case 't':
          bytes.add(0x09);
        case 'b':
          bytes.add(0x08);
        case 'f':
          bytes.add(0x0C);
        case '(':
        case ')':
        case r'\':
          bytes.add(next.codeUnitAt(0));
        case '\n':
          break;
        case '\r':
          if (index + 1 < value.length && value[index + 1] == '\n') index++;
        default:
          if (RegExp(r'[0-7]').hasMatch(next)) {
            var octal = next;
            for (
              var digit = 0;
              digit < 2 &&
                  index + 1 < value.length &&
                  RegExp(r'[0-7]').hasMatch(value[index + 1]);
              digit++
            ) {
              octal += value[++index];
            }
            bytes.add(int.parse(octal, radix: 8) & 0xFF);
          } else {
            bytes.add(next.codeUnitAt(0) & 0xFF);
          }
      }
    }
    return _decodePdfBytes(bytes);
  }

  static String _decodePdfBytes(List<int> bytes) {
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return String.fromCharCodes([
        for (var index = 2; index + 1 < bytes.length; index += 2)
          (bytes[index] << 8) | bytes[index + 1],
      ]);
    }
    const windows1252 = <int, int>{
      0x80: 0x20AC,
      0x82: 0x201A,
      0x83: 0x0192,
      0x84: 0x201E,
      0x85: 0x2026,
      0x86: 0x2020,
      0x87: 0x2021,
      0x88: 0x02C6,
      0x89: 0x2030,
      0x8A: 0x0160,
      0x8B: 0x2039,
      0x8C: 0x0152,
      0x8E: 0x017D,
      0x91: 0x2018,
      0x92: 0x2019,
      0x93: 0x201C,
      0x94: 0x201D,
      0x95: 0x2022,
      0x96: 0x2013,
      0x97: 0x2014,
      0x98: 0x02DC,
      0x99: 0x2122,
      0x9A: 0x0161,
      0x9B: 0x203A,
      0x9C: 0x0153,
      0x9E: 0x017E,
      0x9F: 0x0178,
    };
    return String.fromCharCodes(bytes.map((byte) => windows1252[byte] ?? byte));
  }
}
