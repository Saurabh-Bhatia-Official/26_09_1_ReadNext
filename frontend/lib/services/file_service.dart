import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

class PickedPdfFile {
  const PickedPdfFile({
    required this.name,
    required this.path,
    required this.bytes,
  });

  final String name;
  final String? path;
  final Uint8List bytes;
}

class FileService {
  static Future<String?> pickPdfFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    return file?.path;
  }

  /// Picks a single PDF file and returns its name, path (native only) and bytes (native + web).
  static Future<PickedPdfFile?> pickPdfFileWithData() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw FileSystemException(
        'Selected PDF is empty.',
        file.path ?? file.name,
      );
    }
    return PickedPdfFile(name: file.name, path: file.path, bytes: bytes);
  }

  static Future<List<String>> pickMultiplePdfFiles() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    return files.map((f) => f.path).whereType<String>().toList();
  }

  static Future<List<PickedPdfFile>> pickMultiplePdfFilesWithData() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    final selected = <PickedPdfFile>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw FileSystemException(
          'Selected PDF is empty.',
          file.path ?? file.name,
        );
      }
      selected.add(
        PickedPdfFile(name: file.name, path: file.path, bytes: bytes),
      );
    }
    return selected;
  }

  static Future<List<String>> pickMultipleImageFiles() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'tiff'],
    );
    return files.map((f) => f.path).whereType<String>().toList();
  }

  static Future<List<PickedPdfFile>> pickMultipleImageFilesWithData() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'gif', 'tiff'],
    );
    final selected = <PickedPdfFile>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) {
        selected.add(
          PickedPdfFile(name: file.name, path: file.path, bytes: bytes),
        );
      }
    }
    return selected;
  }

  static Future<String?> pickSingleImageFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    return file?.path;
  }

  static Future<PickedPdfFile?> pickSingleImageFileWithData() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return PickedPdfFile(name: file.name, path: file.path, bytes: bytes);
  }

  static Future<String?> pickDocumentOrImageFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'tiff'],
    );
    return file?.path;
  }

  static Future<PickedPdfFile?> pickDocumentOrImageFileWithData() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'tiff'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return PickedPdfFile(name: file.name, path: file.path, bytes: bytes);
  }

  static Future<List<PickedPdfFile>> pickAnyFilesWithData() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    final selected = <PickedPdfFile>[];
    for (final file in files) {
      final bytes = await file.readAsBytes();
      selected.add(
        PickedPdfFile(name: file.name, path: file.path, bytes: bytes),
      );
    }
    return selected;
  }

  static Future<String?> saveZipArchive({
    required String zipFileName,
    required List<({String name, Uint8List bytes})> entries,
    String? dialogTitle,
  }) async {
    final archive = Archive();
    for (final e in entries) {
      archive.addFile(ArchiveFile(e.name, e.bytes.length, e.bytes));
    }
    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    return saveExportFile(
      fileName: zipFileName,
      bytes: zipBytes,
      extension: 'zip',
      mimeType: 'application/zip',
      dialogTitle: dialogTitle ?? 'Save Archive (.zip)',
    );
  }

  static Future<String?> savePdfFile({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async {
    return saveExportFile(
      fileName: fileName,
      bytes: bytes,
      extension: 'pdf',
      mimeType: 'application/pdf',
      dialogTitle: dialogTitle ?? 'Save PDF Document',
    );
  }

  static Future<String?> saveExportFile({
    required String fileName,
    required Uint8List bytes,
    required String extension,
    required String mimeType,
    String? dialogTitle,
  }) async {
    final saveExtensions = [extension];
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      dialogTitle: dialogTitle ?? 'Save File',
      mimeType: mimeType,
      darwinOptions: DarwinOptions(saveExtensions: saveExtensions),
      windowsOptions: WindowsOptions(saveExtensions: saveExtensions),
      linuxOptions: LinuxOptions(saveExtensions: saveExtensions),
    );

    if (uri == null) return kIsWeb ? fileName : null;

    String? path;
    try {
      if (uri.scheme == 'file') {
        path = uri.toFilePath();
      } else if (uri.path.isNotEmpty) {
        path = uri.path;
      }
    } catch (_) {
      path = uri.toString();
    }

    if (!kIsWeb && path != null) {
      try {
        final f = File(path);
        if (!await f.exists() || await f.length() == 0) {
          await f.writeAsBytes(bytes);
        }
      } catch (_) {}
    }
    return path ?? (kIsWeb ? fileName : null);
  }

  static Future<void> openFileOrFolder(String filePath) async {
    if (kIsWeb) return;
    try {
      if (Platform.isWindows) {
        await Process.run('explorer.exe', ['/select,', filePath]);
      } else if (Platform.isMacOS) {
        await Process.run('open', ['-R', filePath]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [p.dirname(filePath)]);
      }
    } catch (_) {}
  }

  static Future<Uint8List> loadSamplePdf() async {
    final byteData = await rootBundle.load('assets/sample.pdf');
    return byteData.buffer.asUint8List();
  }

  static String getFileName(String path) {
    return p.basename(path);
  }

  static int getFileSize(String path) {
    try {
      final file = File(path);
      return file.lengthSync();
    } catch (_) {
      return 0;
    }
  }
}
