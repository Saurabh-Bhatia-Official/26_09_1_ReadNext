import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img_pkg;
import 'package:pdf/pdf.dart' as pw_pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pfx;
import '../../core/services/pdf_text_extractor.dart';
import 'pdf_organizer_service.dart' show PdfRasterizer;

class SecurityPermissions {
  final bool allowPrinting;
  final bool allowCopying;
  final bool allowModifying;
  final bool allowAnnotating;

  const SecurityPermissions({
    this.allowPrinting = true,
    this.allowCopying = true,
    this.allowModifying = false,
    this.allowAnnotating = true,
  });

  /// ISO 32000-1 Table 22 permission flags (/P signed 32-bit integer).
  int toPdfPermissionFlags() {
    // Reserved bits 7-8 (0xC0) and bits 13-32 (0xFFFFF000) set to 1; bits 1-2 = 0.
    int flags = 0xFFFFF0C0;
    if (allowPrinting) {
      flags |= (1 << 2); // Bit 3: Print
      flags |= (1 << 11); // Bit 12: High-res print
    }
    if (allowModifying) {
      flags |= (1 << 3); // Bit 4: Modify contents
      flags |= (1 << 10); // Bit 11: Assemble document
    }
    if (allowCopying) {
      flags |= (1 << 4); // Bit 5: Copy/extract text & graphics
      flags |= (1 << 9); // Bit 10: Extract for accessibility
    }
    if (allowAnnotating) {
      flags |= (1 << 5); // Bit 6: Add/modify annotations
      flags |= (1 << 8); // Bit 9: Fill existing interactive form fields
    }
    return flags.toSigned(32);
  }

  factory SecurityPermissions.fromPdfPermissionFlags(int pFlags) {
    final unsigned = pFlags.toUnsigned(32);
    return SecurityPermissions(
      allowPrinting: (unsigned & (1 << 2)) != 0,
      allowModifying: (unsigned & (1 << 3)) != 0,
      allowCopying: (unsigned & (1 << 4)) != 0,
      allowAnnotating: (unsigned & (1 << 5)) != 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'allowPrinting': allowPrinting,
        'allowCopying': allowCopying,
        'allowModifying': allowModifying,
        'allowAnnotating': allowAnnotating,
      };

  factory SecurityPermissions.fromMap(Map<String, dynamic> map) => SecurityPermissions(
        allowPrinting: map['allowPrinting'] ?? true,
        allowCopying: map['allowCopying'] ?? true,
        allowModifying: map['allowModifying'] ?? false,
        allowAnnotating: map['allowAnnotating'] ?? true,
      );
}

class _ParsedEncryptInfo {
  final int revision;
  final int version;
  final int keyLengthBits;
  final int permissionsP;
  final Uint8List oBytes;
  final Uint8List uBytes;
  final Uint8List fileId0;

  const _ParsedEncryptInfo({
    required this.revision,
    required this.version,
    required this.keyLengthBits,
    required this.permissionsP,
    required this.oBytes,
    required this.uBytes,
    required this.fileId0,
  });
}

class PdfSecurityService {
  static const List<int> _pdfPadding = [
    0x28, 0xBF, 0x4E, 0x5E, 0x4E, 0x75, 0x8A, 0x41,
    0x64, 0x00, 0x4E, 0x56, 0xFF, 0xFA, 0x01, 0x08,
    0x2E, 0x2E, 0x00, 0xB6, 0xD0, 0x68, 0x3E, 0x80,
    0x2F, 0x0C, 0xA9, 0xFE, 0x64, 0x53, 0x69, 0x7A,
  ];

  static bool _looksLikePdf(Uint8List bytes) {
    if (bytes.length < 16) return false;
    final limit = math.min(bytes.length, 1024);
    final header = latin1.decode(bytes.sublist(0, limit), allowInvalid: true);
    return header.contains('%PDF-');
  }

  /// Protects a PDF with real ISO 32000-1 Revision 3 128-bit RC4 PDF encryption
  /// (`/Encrypt /V 2 /R 3 /Length 128`) and permission bitmask (`/P`).
  static Future<Uint8List> protectPdf({
    required Uint8List pdfBytes,
    required String password,
    String? ownerPassword,
    SecurityPermissions permissions = const SecurityPermissions(),
    void Function(double progress)? onProgress,
    PdfRasterizer? rasterizer,
  }) async {
    if (pdfBytes.isEmpty || !_looksLikePdf(pdfBytes)) {
      throw const FormatException('The selected file is not a valid PDF document.');
    }
    if (password.isEmpty && (ownerPassword == null || ownerPassword.isEmpty)) {
      throw ArgumentError('At least a user or owner password must be provided.');
    }
    final existingInfo = inspectPermissions(pdfBytes);
    if (existingInfo.encrypted) {
      throw StateError(
        'This PDF is already password-protected. Unlock it first before applying new protection.',
      );
    }

    final pwDoc = pw.Document(version: pw_pdf.PdfVersion.pdf_1_4);
    if (rasterizer != null) {
      final rendered = await rasterizer(pdfBytes, scale: 2.0);
      if (rendered.isEmpty) {
        throw const FormatException('The PDF contains no pages to protect.');
      }
      for (int i = 0; i < rendered.length; i++) {
        final page = rendered[i];
        pwDoc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(
                pw.MemoryImage(page.bytes),
                fit: pw.BoxFit.fill,
              ),
            ),
          ),
        );
        onProgress?.call(((i + 1) / rendered.length) * 0.85);
      }
    } else {
      final doc = await pfx.PdfDocument.openData(pdfBytes);
      try {
        final total = doc.pagesCount;
        if (total < 1) {
          throw const FormatException('The PDF contains no pages to protect.');
        }
        final scale = total > 20 ? 1.5 : 2.0;

        for (int p = 1; p <= total; p++) {
          final page = await doc.getPage(p);
          final double w;
          final double h;
          pfx.PdfPageImage? img;
          try {
            w = page.width;
            h = page.height;
            double targetW = w * scale;
            double targetH = h * scale;
            const maxDim = 2400.0;
            if (targetW > maxDim || targetH > maxDim) {
              final ratio = targetW > targetH ? maxDim / targetW : maxDim / targetH;
              targetW *= ratio;
              targetH *= ratio;
            }
            img = await page.render(
              width: targetW.clamp(64.0, maxDim).toDouble(),
              height: targetH.clamp(64.0, maxDim).toDouble(),
              format: pfx.PdfPageImageFormat.png,
              backgroundColor: '#FFFFFF',
            );
          } finally {
            await page.close();
          }
          if (img == null || img.bytes.isEmpty) {
            throw StateError('Failed to render page $p for encryption.');
          }
          Uint8List pageImgBytes = img.bytes;
          final decoded = img_pkg.decodePng(img.bytes);
          if (decoded != null) {
            final jpg = Uint8List.fromList(img_pkg.encodeJpg(decoded, quality: 88));
            if (jpg.isNotEmpty) {
              pageImgBytes = jpg;
            }
          }
          pwDoc.addPage(
            pw.Page(
              pageFormat: pw_pdf.PdfPageFormat(w, h),
              margin: pw.EdgeInsets.zero,
              build: (_) => pw.FullPage(
                ignoreMargins: true,
                child: pw.Image(
                  pw.MemoryImage(pageImgBytes),
                  fit: pw.BoxFit.fill,
                ),
              ),
            ),
          );
          onProgress?.call((p / total) * 0.85);
        }
      } finally {
        await doc.close();
      }
    }

    final basePdfBytes = Uint8List.fromList(await pwDoc.save());
    final encrypted = encryptClassicPdfBytes(
      classicPdfBytes: basePdfBytes,
      userPassword: password,
      ownerPassword: ownerPassword,
      permissions: permissions,
    );
    onProgress?.call(1.0);
    return encrypted;
  }

  /// Applies ISO 32000-1 Revision 3 128-bit RC4 standard encryption to a classic
  /// uncompressed PDF (such as output from `package:pdf`).
  static Uint8List encryptClassicPdfBytes({
    required Uint8List classicPdfBytes,
    required String userPassword,
    String? ownerPassword,
    SecurityPermissions permissions = const SecurityPermissions(),
  }) {
    if (!_looksLikePdf(classicPdfBytes)) {
      throw const FormatException('Invalid PDF bytes for encryption.');
    }
    if (userPassword.isEmpty && (ownerPassword == null || ownerPassword.isEmpty)) {
      throw ArgumentError('At least a user or owner password must be provided.');
    }

    final raw = latin1.decode(classicPdfBytes);
    final startXrefMatch = RegExp(r'startxref\s+(\d+)\s*%%EOF\s*$').firstMatch(raw);
    if (startXrefMatch == null) {
      throw const FormatException('PDF missing classic startxref table.');
    }
    final xrefOffset = int.parse(startXrefMatch.group(1)!);
    final headerEnd = _findFirstObjectOffset(raw);
    final pdfHeader = raw.substring(0, headerEnd);

    final trailerIdx = raw.indexOf('trailer', xrefOffset);
    late final String trailerDictInner;
    late final List<MapEntry<int, ({int offset, int gen, bool inUse})>> activeEntries;
    late final int maxObjNum;

    if (trailerIdx >= 0) {
      final trailerDictStart = raw.indexOf('<<', trailerIdx);
      final trailerDictEnd = _findMatchingDictEnd(raw, trailerDictStart);
      if (trailerDictStart < 0 || trailerDictEnd < 0) {
        throw const FormatException('Malformed PDF trailer dictionary.');
      }
      trailerDictInner = raw.substring(trailerDictStart + 2, trailerDictEnd);
      final xrefEntries = _parseXrefTable(raw.substring(xrefOffset, trailerIdx));
      activeEntries = xrefEntries.entries
          .where((e) => e.value.inUse)
          .toList()
        ..sort((a, b) => a.value.offset.compareTo(b.value.offset));
      maxObjNum = xrefEntries.keys.fold<int>(0, math.max);
    } else {
      // PDF 1.5+ cross-reference stream (/Type /XRef): extract /Root & /Info from
      // the XRef stream dictionary at xrefOffset and collect indirect objects.
      final xrefDictStart = raw.indexOf('<<', xrefOffset);
      final xrefDictEnd = _findMatchingDictEnd(raw, xrefDictStart);
      if (xrefDictStart < 0 || xrefDictEnd < 0) {
        throw const FormatException('PDF missing trailer dictionary.');
      }
      final xrefDictInner = raw.substring(xrefDictStart + 2, xrefDictEnd);
      if (!xrefDictInner.contains('/XRef')) {
        throw const FormatException('PDF missing trailer dictionary.');
      }
      final rootMatch = RegExp(r'/Root\s+\d+\s+\d+\s+R').firstMatch(xrefDictInner);
      if (rootMatch == null) {
        throw const FormatException('Malformed PDF XRef stream: missing /Root.');
      }
      final infoMatch = RegExp(r'/Info\s+\d+\s+\d+\s+R').firstMatch(xrefDictInner);
      trailerDictInner = '${rootMatch.group(0)!}'
          '${infoMatch != null ? ' ${infoMatch.group(0)!}' : ''}';

      final objHeaderMatches = RegExp(
        r'(?:^|[\r\n])(\d+)\s+(\d+)\s+obj\b',
      ).allMatches(raw.substring(0, xrefOffset));
      final parsedEntries = <int, ({int offset, int gen, bool inUse})>{};
      for (final m in objHeaderMatches) {
        final full = m.group(0)!;
        final trimStart = full.indexOf(m.group(1)!);
        final absOffset = m.start + trimStart;
        final objNum = int.parse(m.group(1)!);
        final genNum = int.parse(m.group(2)!);
        parsedEntries[objNum] = (offset: absOffset, gen: genNum, inUse: true);
      }
      activeEntries = parsedEntries.entries.toList()
        ..sort((a, b) => a.value.offset.compareTo(b.value.offset));
      maxObjNum = parsedEntries.keys.fold<int>(0, math.max);
    }

    if (activeEntries.isEmpty) {
      throw const FormatException('PDF contains no indirect objects.');
    }

    // Generate deterministic-but-unique 16-byte File ID
    final seedDigest = md5.convert([
      ...utf8.encode('${DateTime.now().microsecondsSinceEpoch}:${classicPdfBytes.length}'),
      ...classicPdfBytes.sublist(0, math.min(128, classicPdfBytes.length)),
    ]);
    final fileId = Uint8List.fromList(seedDigest.bytes);

    final effectiveOwner =
        (ownerPassword != null && ownerPassword.isNotEmpty) ? ownerPassword : userPassword;
    final pFlags = permissions.toPdfPermissionFlags();
    final oValue = _computeOwnerValue(userPassword, effectiveOwner, 3, 16);
    final encKey = _computeEncryptionKey(userPassword, oValue, pFlags, fileId, 3, 16);
    final uValue = _computeUserValueRev3(encKey, fileId);

    final encryptObjNum = maxObjNum + 1;

    final out = BytesBuilder(copy: false);
    out.add(latin1.encode(pdfHeader));

    final newOffsets = <int, int>{};
    for (int i = 0; i < activeEntries.length; i++) {
      final objNum = activeEntries[i].key;
      final startOff = activeEntries[i].value.offset;
      final endOff = (i + 1 < activeEntries.length)
          ? activeEntries[i + 1].value.offset
          : xrefOffset;

      final objBytes = classicPdfBytes.sublist(startOff, endOff);
      final objKey = _deriveObjectKey(encKey, objNum, 0);
      final encryptedObjBytes = _encryptIndirectObject(objBytes, objKey);

      newOffsets[objNum] = out.length;
      out.add(encryptedObjBytes);
      if (encryptedObjBytes.isNotEmpty && encryptedObjBytes.last != 0x0A) {
        out.addByte(0x0A);
      }
    }

    // Emit /Encrypt dictionary object (not itself encrypted!)
    final idHex = _bytesToHex(fileId);
    final oHex = _bytesToHex(oValue);
    final uHex = _bytesToHex(uValue);
    newOffsets[encryptObjNum] = out.length;
    out.add(
      latin1.encode(
        '$encryptObjNum 0 obj\n'
        '<< /Filter /Standard /V 2 /R 3 /Length 128 /P $pFlags /O <$oHex> /U <$uHex> >>\n'
        'endobj\n',
      ),
    );

    final newXrefOffset = out.length;
    final totalSize = encryptObjNum + 1;
    out.add(latin1.encode('xref\n0 $totalSize\n'));
    out.add(latin1.encode('0000000000 65535 f \n'));
    for (int n = 1; n < totalSize; n++) {
      final off = newOffsets[n];
      if (off == null) {
        out.add(latin1.encode('0000000000 65535 f \n'));
      } else {
        out.add(latin1.encode('${off.toString().padLeft(10, '0')} 00000 n \n'));
      }
    }

    // Clean any existing /Size, /Encrypt, /ID in trailer dict and emit updated trailer
    var cleanedTrailer = trailerDictInner
        .replaceAll(RegExp(r'/Size\s+\d+'), '')
        .replaceAll(RegExp(r'/Encrypt\s+\d+\s+\d+\s+R'), '')
        .replaceAll(RegExp(r'/ID\s*\[[^\]]*\]'), '')
        .trim();

    out.add(
      latin1.encode(
        'trailer\n'
        '<< $cleanedTrailer /Size $totalSize /Encrypt $encryptObjNum 0 R /ID [<$idHex><$idHex>] >>\n'
        'startxref\n'
        '$newXrefOffset\n'
        '%%EOF\n',
      ),
    );

    return out.toBytes();
  }

  /// Verifies whether [password] unlocks [pdfBytes] (user or owner password).
  /// Supports standard ISO 32000-1 RC4 (/R 2, /R 3) and legacy ReadNext trailers.
  static bool verifyPassword(Uint8List pdfBytes, String password) {
    try {
      final raw = latin1.decode(pdfBytes, allowInvalid: true);

      // 1) Legacy ReadNext trailer check (kept for backwards compatibility)
      final hashRegex = RegExp(r'%PassHash:\s*([a-fA-F0-9]+)');
      final ownerRegex = RegExp(r'%OwnerHash:\s*([a-fA-F0-9]+)');
      final hashMatch = hashRegex.firstMatch(raw);
      final ownerMatch = ownerRegex.firstMatch(raw);
      if (hashMatch != null || ownerMatch != null) {
        final testHash = sha256.convert(utf8.encode(password)).toString();
        if (hashMatch != null && hashMatch.group(1) == testHash) return true;
        if (ownerMatch != null && ownerMatch.group(1) == testHash) return true;
        return false;
      }

      // 2) Standard PDF /Encrypt dictionary verification
      if (!raw.contains('/Encrypt')) {
        return true; // Document is not encrypted
      }
      final parsed = _parseEncryptInfo(pdfBytes, raw);
      if (parsed == null) {
        return false;
      }
      if (parsed.revision <= 3) {
        final keyLenBytes = (parsed.keyLengthBits ~/ 8).clamp(5, 16);
        if (_authenticateUserPassword(password, parsed, keyLenBytes)) {
          return true;
        }
        if (_authenticateOwnerPassword(password, parsed, keyLenBytes)) {
          return true;
        }
        return false;
      }

      // AES (/R >= 4): cannot verify purely with MD5/RC4; verify asynchronously
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Verifies password including AES (/R >= 4) documents via PDFium.
  static Future<bool> verifyPasswordAsync(
    Uint8List pdfBytes,
    String password,
  ) async {
    final raw = latin1.decode(pdfBytes, allowInvalid: true);
    if (!raw.contains('/Encrypt') && !raw.contains('%PassHash:')) {
      return true;
    }
    final parsed = _parseEncryptInfo(pdfBytes, raw);
    if (parsed != null && parsed.revision <= 3) {
      return verifyPassword(pdfBytes, password);
    }
    if (raw.contains('%PassHash:')) {
      return verifyPassword(pdfBytes, password);
    }
    try {
      final doc = await pfx.PdfDocument.openData(pdfBytes, password: password);
      await doc.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Removes password protection after strictly verifying [password].
  /// Never silently falls back to opening without password.
  static Future<Uint8List> removePassword({
    required Uint8List protectedBytes,
    required String password,
    void Function(double progress)? onProgress,
    PdfRasterizer? rasterizer,
  }) async {
    if (protectedBytes.isEmpty || !_looksLikePdf(protectedBytes)) {
      throw const FormatException('The selected file is not a valid PDF document.');
    }
    if (password.isEmpty) {
      throw ArgumentError('Password is required to unlock this PDF.');
    }

    final raw = latin1.decode(protectedBytes, allowInvalid: true);
    final info = inspectPermissions(protectedBytes);
    if (!info.encrypted) {
      throw StateError('This PDF is not password protected.');
    }

    // Check legacy or standard R<=3 password immediately before opening PDF engine
    final parsed = _parseEncryptInfo(protectedBytes, raw);
    if (raw.contains('%PassHash:') || (parsed != null && parsed.revision <= 3)) {
      final valid = verifyPassword(protectedBytes, password);
      if (!valid) {
        throw Exception('Incorrect password. Unable to unlock PDF.');
      }
    }

    final pwDoc = pw.Document(version: pw_pdf.PdfVersion.pdf_1_4);
    if (rasterizer != null) {
      final pages = await rasterizer(protectedBytes, scale: 2.0);
      for (int i = 0; i < pages.length; i++) {
        final page = pages[i];
        pwDoc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(pw.MemoryImage(page.bytes), fit: pw.BoxFit.fill),
            ),
          ),
        );
        onProgress?.call((i + 1) / pages.length);
      }
      return Uint8List.fromList(await pwDoc.save());
    }

    // If the user passed the owner password to open an R3 PDF, PDFium accepts
    // both owner and user passwords via openData(bytes, password: password).
    final doc = await pfx.PdfDocument.openData(
      protectedBytes,
      password: password,
    );
    try {
      final total = doc.pagesCount;
      if (total < 1) {
        throw const FormatException('The PDF contains no pages.');
      }
      final scale = total > 20 ? 1.5 : 2.0;

      for (int p = 1; p <= total; p++) {
        final page = await doc.getPage(p);
        final double w;
        final double h;
        pfx.PdfPageImage? img;
        try {
          w = page.width;
          h = page.height;
          double targetW = w * scale;
          double targetH = h * scale;
          const maxDim = 2400.0;
          if (targetW > maxDim || targetH > maxDim) {
            final ratio = targetW > targetH ? maxDim / targetW : maxDim / targetH;
            targetW *= ratio;
            targetH *= ratio;
          }
          img = await page.render(
            width: targetW.clamp(64.0, maxDim).toDouble(),
            height: targetH.clamp(64.0, maxDim).toDouble(),
            format: pfx.PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
        } finally {
          await page.close();
        }
        if (img == null || img.bytes.isEmpty) {
          throw StateError('Failed to render unlocked page $p.');
        }
        Uint8List outImg = img.bytes;
        final decoded = img_pkg.decodePng(img.bytes);
        if (decoded != null) {
          final jpg = Uint8List.fromList(img_pkg.encodeJpg(decoded, quality: 88));
          if (jpg.isNotEmpty) {
            outImg = jpg;
          }
        }
        pwDoc.addPage(
          pw.Page(
            pageFormat: pw_pdf.PdfPageFormat(w, h),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(pw.MemoryImage(outImg), fit: pw.BoxFit.fill),
            ),
          ),
        );
        onProgress?.call(p / total);
      }

      final unlocked = Uint8List.fromList(await pwDoc.save());
      if (PdfTextExtractor.parse(unlocked).pageCount < total &&
          !_looksLikePdf(unlocked)) {
        throw StateError('Decrypted PDF verification failed.');
      }
      return unlocked;
    } finally {
      await doc.close();
    }
  }

  /// Checks if a PDF is encrypted or password-protected.
  static Future<bool> isPdfEncrypted(Uint8List bytes) async {
    try {
      final raw = latin1.decode(bytes, allowInvalid: true);
      if (raw.contains('%PassHash:') || raw.contains('/Encrypt')) {
        return true;
      }
      final doc = await pfx.PdfDocument.openData(bytes);
      await doc.close();
      return false;
    } catch (_) {
      return true;
    }
  }

  /// Inspects embedded permission metadata and encryption markers on a PDF.
  static ({
    bool encrypted,
    bool standardEncryption,
    bool requiresPasswordToOpen,
    SecurityPermissions permissions,
    String summary,
  }) inspectPermissions(Uint8List bytes) {
    final raw = latin1.decode(bytes, allowInvalid: true);
    final standard = raw.contains('/Encrypt');
    final hasTrailer = raw.contains('%PassHash:');
    var perms = const SecurityPermissions();
    bool requiresOpenPassword = false;

    if (standard) {
      final parsed = _parseEncryptInfo(bytes, raw);
      if (parsed != null) {
        perms = SecurityPermissions.fromPdfPermissionFlags(parsed.permissionsP);
        if (parsed.revision <= 3) {
          final keyLenBytes = (parsed.keyLengthBits ~/ 8).clamp(5, 16);
          requiresOpenPassword = !_authenticateUserPassword(
            '',
            parsed,
            keyLenBytes,
          );
        } else {
          requiresOpenPassword = true;
        }
      } else {
        requiresOpenPassword = true;
      }
    } else if (hasTrailer) {
      requiresOpenPassword = true;
      final permMatch = RegExp(r'%Perms:\s*(\{[^\r\n]*\})').firstMatch(raw);
      if (permMatch != null) {
        try {
          final decoded = jsonDecode(permMatch.group(1)!);
          if (decoded is Map<String, dynamic>) {
            perms = SecurityPermissions.fromMap(decoded);
          }
        } catch (_) {}
      }
    }

    final summary = standard
        ? '128-bit Standard PDF Encryption '
            '(Print: ${perms.allowPrinting ? 'Allowed' : 'Blocked'}, '
            'Copy: ${perms.allowCopying ? 'Allowed' : 'Blocked'}, '
            'Modify: ${perms.allowModifying ? 'Allowed' : 'Blocked'})'
        : hasTrailer
        ? 'Protected with ReadNext Security Policy '
            '(Print: ${perms.allowPrinting ? 'Allowed' : 'Blocked'}, '
            'Copy: ${perms.allowCopying ? 'Allowed' : 'Blocked'}, '
            'Modify: ${perms.allowModifying ? 'Allowed' : 'Blocked'})'
        : 'Unencrypted · All permissions allowed';

    return (
      encrypted: standard || hasTrailer,
      standardEncryption: standard,
      requiresPasswordToOpen: requiresOpenPassword,
      permissions: perms,
      summary: summary,
    );
  }

  // ---- Pure-Dart ISO 32000-1 RC4 Standard Security Handler Helpers ----

  static Uint8List _padPassword(String password) {
    final pwdBytes = utf8.encode(password);
    final padded = Uint8List(32);
    final copyLen = math.min(pwdBytes.length, 32);
    for (int i = 0; i < copyLen; i++) {
      padded[i] = pwdBytes[i];
    }
    for (int i = copyLen; i < 32; i++) {
      padded[i] = _pdfPadding[i - copyLen];
    }
    return padded;
  }

  static Uint8List _rc4(Uint8List key, Uint8List data) {
    final s = List<int>.generate(256, (i) => i);
    int j = 0;
    for (int i = 0; i < 256; i++) {
      j = (j + s[i] + key[i % key.length]) & 0xFF;
      final tmp = s[i];
      s[i] = s[j];
      s[j] = tmp;
    }
    final out = Uint8List(data.length);
    int i = 0;
    j = 0;
    for (int k = 0; k < data.length; k++) {
      i = (i + 1) & 0xFF;
      j = (j + s[i]) & 0xFF;
      final tmp = s[i];
      s[i] = s[j];
      s[j] = tmp;
      out[k] = data[k] ^ s[(s[i] + s[j]) & 0xFF];
    }
    return out;
  }

  static Uint8List _computeOwnerRc4Key(
    String ownerPassword,
    int revision,
    int keyLenBytes,
  ) {
    final paddedOwner = _padPassword(ownerPassword);
    Uint8List d = Uint8List.fromList(md5.convert(paddedOwner).bytes);
    if (revision >= 3) {
      for (int i = 0; i < 50; i++) {
        d = Uint8List.fromList(md5.convert(d).bytes);
      }
    }
    return Uint8List.fromList(d.sublist(0, keyLenBytes));
  }

  static Uint8List _computeOwnerValue(
    String userPassword,
    String ownerPassword,
    int revision,
    int keyLenBytes,
  ) {
    final rc4Key = _computeOwnerRc4Key(ownerPassword, revision, keyLenBytes);
    Uint8List data = _rc4(rc4Key, _padPassword(userPassword));
    if (revision >= 3) {
      final iterKey = Uint8List(keyLenBytes);
      for (int i = 1; i <= 19; i++) {
        for (int k = 0; k < keyLenBytes; k++) {
          iterKey[k] = rc4Key[k] ^ i;
        }
        data = _rc4(iterKey, data);
      }
    }
    return data;
  }

  static Uint8List _computeEncryptionKey(
    String userPassword,
    Uint8List oValue,
    int permissionsP,
    Uint8List fileId0,
    int revision,
    int keyLenBytes,
  ) {
    final padded = _padPassword(userPassword);
    final pBytes = <int>[
      permissionsP & 0xFF,
      (permissionsP >> 8) & 0xFF,
      (permissionsP >> 16) & 0xFF,
      (permissionsP >> 24) & 0xFF,
    ];
    Uint8List digest = Uint8List.fromList(
      md5.convert([...padded, ...oValue, ...pBytes, ...fileId0]).bytes,
    );
    if (revision >= 3) {
      for (int i = 0; i < 50; i++) {
        digest = Uint8List.fromList(
          md5.convert(digest.sublist(0, keyLenBytes)).bytes,
        );
      }
    }
    return Uint8List.fromList(digest.sublist(0, keyLenBytes));
  }

  static Uint8List _computeUserValueRev3(Uint8List encKey, Uint8List fileId0) {
    final digest = md5.convert([..._pdfPadding, ...fileId0]).bytes;
    Uint8List u16 = _rc4(encKey, Uint8List.fromList(digest));
    final iterKey = Uint8List(encKey.length);
    for (int i = 1; i <= 19; i++) {
      for (int k = 0; k < encKey.length; k++) {
        iterKey[k] = encKey[k] ^ i;
      }
      u16 = _rc4(iterKey, u16);
    }
    final out = Uint8List(32);
    out.setRange(0, 16, u16);
    return out;
  }

  static bool _authenticateUserPassword(
    String password,
    _ParsedEncryptInfo info,
    int keyLenBytes,
  ) {
    final key = _computeEncryptionKeyFromPadded(
      _padPassword(password),
      info.oBytes,
      info.permissionsP,
      info.fileId0,
      info.revision,
      keyLenBytes,
    );
    if (info.revision == 2) {
      final expected = _rc4(key, Uint8List.fromList(_pdfPadding));
      return _bytesEqual(expected, info.uBytes, 32);
    }
    final expectedU = _computeUserValueRev3(key, info.fileId0);
    return _bytesEqual(expectedU, info.uBytes, 16);
  }

  static bool _authenticateOwnerPassword(
    String ownerPassword,
    _ParsedEncryptInfo info,
    int keyLenBytes,
  ) {
    if (info.oBytes.length < 32) return false;
    final rc4Key = _computeOwnerRc4Key(ownerPassword, info.revision, keyLenBytes);
    Uint8List recovered = Uint8List.fromList(info.oBytes.sublist(0, 32));
    if (info.revision >= 3) {
      final iterKey = Uint8List(keyLenBytes);
      for (int i = 19; i >= 1; i--) {
        for (int k = 0; k < keyLenBytes; k++) {
          iterKey[k] = rc4Key[k] ^ i;
        }
        recovered = _rc4(iterKey, recovered);
      }
    }
    recovered = _rc4(rc4Key, recovered);

    final key = _computeEncryptionKeyFromPadded(
      recovered,
      info.oBytes,
      info.permissionsP,
      info.fileId0,
      info.revision,
      keyLenBytes,
    );
    if (info.revision == 2) {
      final expected = _rc4(key, Uint8List.fromList(_pdfPadding));
      return _bytesEqual(expected, info.uBytes, 32);
    }
    final expectedU = _computeUserValueRev3(key, info.fileId0);
    return _bytesEqual(expectedU, info.uBytes, 16);
  }

  static Uint8List _computeEncryptionKeyFromPadded(
    Uint8List padded32,
    Uint8List oValue,
    int permissionsP,
    Uint8List fileId0,
    int revision,
    int keyLenBytes,
  ) {
    final pBytes = <int>[
      permissionsP & 0xFF,
      (permissionsP >> 8) & 0xFF,
      (permissionsP >> 16) & 0xFF,
      (permissionsP >> 24) & 0xFF,
    ];
    Uint8List digest = Uint8List.fromList(
      md5.convert([...padded32, ...oValue, ...pBytes, ...fileId0]).bytes,
    );
    if (revision >= 3) {
      for (int i = 0; i < 50; i++) {
        digest = Uint8List.fromList(
          md5.convert(digest.sublist(0, keyLenBytes)).bytes,
        );
      }
    }
    return Uint8List.fromList(digest.sublist(0, keyLenBytes));
  }

  static bool _bytesEqual(Uint8List a, Uint8List b, int count) {
    if (a.length < count || b.length < count) return false;
    for (int i = 0; i < count; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static Uint8List _deriveObjectKey(
    Uint8List encKey,
    int objNum,
    int genNum,
  ) {
    final input = <int>[
      ...encKey,
      objNum & 0xFF,
      (objNum >> 8) & 0xFF,
      (objNum >> 16) & 0xFF,
      genNum & 0xFF,
      (genNum >> 8) & 0xFF,
    ];
    final digest = md5.convert(input).bytes;
    final len = math.min(encKey.length + 5, 16);
    return Uint8List.fromList(digest.sublist(0, len));
  }

  static Uint8List _encryptIndirectObject(Uint8List objBytes, Uint8List objKey) {
    final raw = latin1.decode(objBytes);
    final streamKw = RegExp(r'\bstream\r?\n').firstMatch(raw);
    if (streamKw == null) {
      return latin1.encode(_encryptNonStreamSegment(raw, objKey));
    }

    final beforeStream = raw.substring(0, streamKw.start);
    final eolAfterStream = raw.substring(streamKw.start, streamKw.end);
    final dataStart = streamKw.end;

    int? declaredLen;
    final lenMatch = RegExp(r'/Length\s+(\d+)\b').firstMatch(beforeStream);
    if (lenMatch != null) {
      declaredLen = int.tryParse(lenMatch.group(1)!);
    }

    final endStreamIdx = raw.indexOf('endstream', dataStart);
    if (endStreamIdx < 0) {
      return latin1.encode(_encryptNonStreamSegment(raw, objKey));
    }

    int dataEnd = endStreamIdx;
    if (declaredLen != null && dataStart + declaredLen <= endStreamIdx) {
      dataEnd = dataStart + declaredLen;
    } else {
      if (dataEnd > dataStart && raw.codeUnitAt(dataEnd - 1) == 0x0A) {
        dataEnd--;
        if (dataEnd > dataStart && raw.codeUnitAt(dataEnd - 1) == 0x0D) {
          dataEnd--;
        }
      }
    }

    final streamData = objBytes.sublist(dataStart, dataEnd);
    final encryptedStream = _rc4(objKey, streamData);
    final tail = raw.substring(dataEnd);

    final out = BytesBuilder(copy: false);
    out.add(latin1.encode(_encryptNonStreamSegment(beforeStream, objKey)));
    out.add(latin1.encode(eolAfterStream));
    out.add(encryptedStream);
    out.add(latin1.encode(tail));
    return out.toBytes();
  }

  static String _encryptNonStreamSegment(String src, Uint8List objKey) {
    final buf = StringBuffer();
    int i = 0;
    final n = src.length;
    while (i < n) {
      final ch = src.codeUnitAt(i);
      if (ch == 0x25) {
        // '%' comment until EOL
        final nl = src.indexOf('\n', i);
        if (nl < 0) {
          buf.write(src.substring(i));
          break;
        }
        buf.write(src.substring(i, nl + 1));
        i = nl + 1;
      } else if (ch == 0x3C) {
        // '<': could be '<<' or hex string '<...>'
        if (i + 1 < n && src.codeUnitAt(i + 1) == 0x3C) {
          buf.write('<<');
          i += 2;
        } else {
          final close = src.indexOf('>', i + 1);
          if (close < 0) {
            buf.write(src.substring(i));
            break;
          }
          final hexBody = src.substring(i + 1, close);
          final rawHexBytes = _decodeHexString(hexBody);
          final encrypted = _rc4(objKey, rawHexBytes);
          buf.write('<${_bytesToHex(encrypted)}>');
          i = close + 1;
        }
      } else if (ch == 0x28) {
        // '(' literal PDF string
        final parsed = _consumeLiteralString(src, i);
        final encrypted = _rc4(objKey, parsed.bytes);
        buf.write('(${_escapePdfLiteral(encrypted)})');
        i = parsed.nextIndex;
      } else {
        buf.writeCharCode(ch);
        i++;
      }
    }
    return buf.toString();
  }

  static ({Uint8List bytes, int nextIndex}) _consumeLiteralString(
    String src,
    int openParenIdx,
  ) {
    final out = <int>[];
    int i = openParenIdx + 1;
    int depth = 1;
    while (i < src.length && depth > 0) {
      final c = src.codeUnitAt(i);
      if (c == 0x5C && i + 1 < src.length) {
        final next = src.codeUnitAt(i + 1);
        switch (next) {
          case 0x6E: // n
            out.add(0x0A);
            i += 2;
          case 0x72: // r
            out.add(0x0D);
            i += 2;
          case 0x74: // t
            out.add(0x09);
            i += 2;
          case 0x62: // b
            out.add(0x08);
            i += 2;
          case 0x66: // f
            out.add(0x0C);
            i += 2;
          case 0x0A: // line continuation \LF
            i += 2;
          case 0x0D: // \CR or \CRLF
            i += (i + 2 < src.length && src.codeUnitAt(i + 2) == 0x0A) ? 3 : 2;
          default:
            if (next >= 0x30 && next <= 0x37) {
              // octal \ddd
              int oct = 0;
              int count = 0;
              while (count < 3 && i + 1 + count < src.length) {
                final oc = src.codeUnitAt(i + 1 + count);
                if (oc < 0x30 || oc > 0x37) break;
                oct = (oct << 3) | (oc - 0x30);
                count++;
              }
              out.add(oct & 0xFF);
              i += 1 + count;
            } else {
              out.add(next & 0xFF);
              i += 2;
            }
        }
      } else if (c == 0x28) {
        depth++;
        out.add(c);
        i++;
      } else if (c == 0x29) {
        depth--;
        if (depth > 0) out.add(c);
        i++;
      } else {
        out.add(c & 0xFF);
        i++;
      }
    }
    return (bytes: Uint8List.fromList(out), nextIndex: i);
  }

  static String _escapePdfLiteral(Uint8List bytes) {
    final buf = StringBuffer();
    for (final b in bytes) {
      switch (b) {
        case 0x5C:
          buf.write(r'\\');
        case 0x28:
          buf.write(r'\(');
        case 0x29:
          buf.write(r'\)');
        case 0x0A:
          buf.write(r'\n');
        case 0x0D:
          buf.write(r'\r');
        default:
          buf.writeCharCode(b);
      }
    }
    return buf.toString();
  }

  static Uint8List _decodeHexString(String hexStr) {
    final clean = hexStr.replaceAll(RegExp(r'\s+'), '');
    final padded = clean.length.isOdd ? '${clean}0' : clean;
    final out = Uint8List(padded.length ~/ 2);
    for (int i = 0; i < padded.length; i += 2) {
      out[i ~/ 2] = int.tryParse(padded.substring(i, i + 2), radix: 16) ?? 0;
    }
    return out;
  }

  static String _bytesToHex(Uint8List bytes) {
    final buf = StringBuffer();
    for (final b in bytes) {
      buf.write(b.toRadixString(16).padLeft(2, '0').toUpperCase());
    }
    return buf.toString();
  }

  static int _findFirstObjectOffset(String raw) {
    final match = RegExp(r'\b\d+\s+\d+\s+obj\b').firstMatch(raw);
    if (match == null) {
      throw const FormatException('Could not locate first PDF object.');
    }
    return match.start;
  }

  static int _findMatchingDictEnd(String raw, int dictStart) {
    if (dictStart < 0) return -1;
    int depth = 0;
    int i = dictStart;
    while (i + 1 < raw.length) {
      if (raw[i] == '<' && raw[i + 1] == '<') {
        depth++;
        i += 2;
      } else if (raw[i] == '>' && raw[i + 1] == '>') {
        depth--;
        if (depth == 0) return i;
        i += 2;
      } else {
        i++;
      }
    }
    return -1;
  }

  static Map<int, ({int offset, int gen, bool inUse})> _parseXrefTable(
    String xrefSection,
  ) {
    final entries = <int, ({int offset, int gen, bool inUse})>{};
    final lines = const LineSplitter().convert(xrefSection);
    int idx = 0;
    while (idx < lines.length && !lines[idx].trim().startsWith('xref')) {
      idx++;
    }
    idx++; // skip 'xref'
    while (idx < lines.length) {
      final headerLine = lines[idx].trim();
      if (headerLine.isEmpty) {
        idx++;
        continue;
      }
      final parts = headerLine.split(RegExp(r'\s+'));
      if (parts.length == 2 &&
          int.tryParse(parts[0]) != null &&
          int.tryParse(parts[1]) != null) {
        int objNum = int.parse(parts[0]);
        final count = int.parse(parts[1]);
        idx++;
        for (int k = 0; k < count && idx < lines.length; k++, idx++) {
          final entryParts = lines[idx].trim().split(RegExp(r'\s+'));
          if (entryParts.length >= 3) {
            final off = int.tryParse(entryParts[0]) ?? 0;
            final gen = int.tryParse(entryParts[1]) ?? 0;
            final inUse = entryParts[2] == 'n';
            entries[objNum + k] = (offset: off, gen: gen, inUse: inUse);
          }
        }
      } else {
        idx++;
      }
    }
    return entries;
  }

  static _ParsedEncryptInfo? _parseEncryptInfo(Uint8List bytes, String raw) {
    try {
      final encRefMatch = RegExp(
        r'/Encrypt\s+(\d+)\s+(\d+)\s+R',
      ).allMatches(raw);
      if (encRefMatch.isEmpty) return null;
      final lastRef = encRefMatch.last;
      final encObjNum = lastRef.group(1)!;
      final encGenNum = lastRef.group(2)!;

      final objMatch = RegExp(
        '(?:^|[\\r\\n])$encObjNum\\s+$encGenNum\\s+obj\\b',
      ).firstMatch(raw);
      if (objMatch == null) return null;
      final dictStart = raw.indexOf('<<', objMatch.end);
      final dictEnd = _findMatchingDictEnd(raw, dictStart);
      if (dictStart < 0 || dictEnd < 0) return null;
      final encDict = raw.substring(dictStart + 2, dictEnd);

      final v = _extractIntField(encDict, 'V') ?? 2;
      final r = _extractIntField(encDict, 'R') ?? 3;
      final len = _extractIntField(encDict, 'Length') ?? (r >= 3 ? 128 : 40);
      final p = _extractIntField(encDict, 'P') ?? -3904;

      final oBytes = _extractPdfByteStringField(encDict, 'O');
      final uBytes = _extractPdfByteStringField(encDict, 'U');
      final idBytes = _extractFirstIdBytes(raw) ?? Uint8List(16);

      if (oBytes == null || uBytes == null) return null;
      return _ParsedEncryptInfo(
        revision: r,
        version: v,
        keyLengthBits: len,
        permissionsP: p,
        oBytes: oBytes,
        uBytes: uBytes,
        fileId0: idBytes,
      );
    } catch (_) {
      return null;
    }
  }

  static int? _extractIntField(String dict, String key) {
    final m = RegExp('/$key\\s+(-?\\d+)\\b').firstMatch(dict);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  static Uint8List? _extractPdfByteStringField(String dict, String key) {
    final m = RegExp('/$key\\s*([<(])').firstMatch(dict);
    if (m == null) return null;
    final tokenStart = m.start + m.group(0)!.length - 1;
    if (dict[tokenStart] == '<') {
      final close = dict.indexOf('>', tokenStart + 1);
      if (close < 0) return null;
      return _decodeHexString(dict.substring(tokenStart + 1, close));
    }
    return _consumeLiteralString(dict, tokenStart).bytes;
  }

  static Uint8List? _extractFirstIdBytes(String raw) {
    final m = RegExp(r'/ID\s*\[\s*([<(])').allMatches(raw);
    if (m.isEmpty) return null;
    final last = m.last;
    final tokenStart = last.end - 1;
    if (raw[tokenStart] == '<') {
      final close = raw.indexOf('>', tokenStart + 1);
      if (close < 0) return null;
      return _decodeHexString(raw.substring(tokenStart + 1, close));
    }
    return _consumeLiteralString(raw, tokenStart).bytes;
  }
}
