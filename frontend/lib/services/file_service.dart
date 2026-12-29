import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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
    final normalizedExt = extension
        .trim()
        .replaceFirst(RegExp(r'^\.'), '')
        .toLowerCase();
    if (bytes.isEmpty) {
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'Cannot save an empty ${normalizedExt.toUpperCase()} file.',
      );
    }

    final normalizedFileName = fileName.toLowerCase().endsWith('.$normalizedExt')
        ? fileName
        : '$fileName.$normalizedExt';
    final saveExtensions = [normalizedExt];

    final uri = await FilePicker.saveFile(
      fileName: normalizedFileName,
      bytes: bytes,
      dialogTitle: dialogTitle ?? 'Save File',
      mimeType: mimeType,
      darwinOptions: DarwinOptions(saveExtensions: saveExtensions),
      windowsOptions: WindowsOptions(saveExtensions: saveExtensions),
      linuxOptions: LinuxOptions(saveExtensions: saveExtensions),
    );

    if (uri == null) return kIsWeb ? normalizedFileName : null;

    if (uri.scheme == 'content') {
      // Android SAF URIs are written directly by FilePicker.saveFile.
      return uri.toString();
    }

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

    if (!kIsWeb && path != null && path.isNotEmpty) {
      if (p.extension(path).isEmpty) {
        path = '$path.$normalizedExt';
      }
      await writeVerifiedFile(bytes: bytes, targetPath: path);
    }
    return path ?? (kIsWeb ? normalizedFileName : null);
  }

  /// Writes [bytes] atomically (when safe) to [targetPath], flushes, and
  /// verifies file existence and exact byte length.
  static Future<File> writeVerifiedFile({
    required Uint8List bytes,
    required String targetPath,
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'Cannot write an empty file to $targetPath',
      );
    }
    final targetFile = File(targetPath);
    await targetFile.parent.create(recursive: true);

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final tempFile = File('$targetPath.$stamp.tmp');
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      final moved = await tempFile.rename(targetPath);
      final exists = await moved.exists();
      final actualLen = exists ? await moved.length() : -1;
      if (!exists || actualLen != bytes.length) {
        throw FileSystemException(
          'File verification failed after write (expected ${bytes.length} bytes, got $actualLen).',
          targetPath,
        );
      }
      return moved;
    } catch (e) {
      // Fall back to direct flushed write only if temp rename was blocked on the filesystem,
      // while still rethrowing genuine permission or lock failures.
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      if (e is FileSystemException && e.message.contains('verification')) {
        rethrow;
      }
      await targetFile.writeAsBytes(bytes, flush: true);
      final exists = await targetFile.exists();
      final actualLen = exists ? await targetFile.length() : -1;
      if (!exists || actualLen != bytes.length) {
        throw FileSystemException(
          'Unable to verify saved file at $targetPath (expected ${bytes.length} bytes, got $actualLen).',
          targetPath,
        );
      }
      return targetFile;
    }
  }

  /// Writes one or more converted images into [directory] and verifies every file.
  static Future<List<String>> saveImagesToDirectory({
    required List<({String fileName, Uint8List bytes})> images,
    required Directory directory,
  }) async {
    if (images.isEmpty) {
      throw ArgumentError('No images provided to save.');
    }
    await directory.create(recursive: true);
    final savedPaths = <String>[];
    for (final img in images) {
      final safeName = p.basename(img.fileName);
      final targetPath = p.join(directory.path, safeName);
      final written = await writeVerifiedFile(
        bytes: img.bytes,
        targetPath: targetPath,
      );
      savedPaths.add(written.path);
    }
    return savedPaths;
  }

  /// Saves converted images cleanly on Web (single image or ZIP) and Native
  /// (single save dialog, directory picker, or Downloads/Documents folder).
  static Future<String?> saveConvertedImages({
    required List<({String fileName, Uint8List bytes})> images,
    required String formatExtension,
    String folderPrefix = 'ReadNext_Images',
    String? targetDirectory,
    bool promptSingleSaveDialog = true,
  }) async {
    if (images.isEmpty) {
      throw ArgumentError('No images to export.');
    }
    final ext = formatExtension.trim().toLowerCase() == 'jpg' ? 'jpg' : 'png';
    final mime = ext == 'jpg' ? 'image/jpeg' : 'image/png';

    if (kIsWeb) {
      if (images.length == 1) {
        return saveExportFile(
          fileName: images.first.fileName,
          bytes: images.first.bytes,
          extension: ext,
          mimeType: mime,
          dialogTitle: 'Download Page Image',
        );
      }
      return saveZipArchive(
        zipFileName:
            '${folderPrefix}_${DateTime.now().millisecondsSinceEpoch}.zip',
        entries: [
          for (final img in images) (name: img.fileName, bytes: img.bytes),
        ],
        dialogTitle: 'Download Page Images (.zip)',
      );
    }

    if (targetDirectory != null && targetDirectory.trim().isNotEmpty) {
      final dir = Directory(targetDirectory);
      await saveImagesToDirectory(images: images, directory: dir);
      return dir.path;
    }

    if (images.length == 1 && promptSingleSaveDialog) {
      return saveExportFile(
        fileName: images.first.fileName,
        bytes: images.first.bytes,
        extension: ext,
        mimeType: mime,
        dialogTitle: 'Save Page Image',
      );
    }

    String? chosenRoot;
    try {
      final pickedDir = await FilePicker.pickDirectory(
        dialogTitle: 'Choose folder to save ${images.length} images',
      );
      if (pickedDir == null) {
        return null;
      }
      chosenRoot = pickedDir.scheme == 'file'
          ? pickedDir.toFilePath()
          : pickedDir.path;
    } on MissingPluginException {
      chosenRoot = null;
    } on UnimplementedError {
      chosenRoot = null;
    }

    if (chosenRoot == null || chosenRoot.isEmpty) {
      final fallbackDir =
          await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
      chosenRoot = fallbackDir.path;
    }

    final exportDir = Directory(
      p.join(
        chosenRoot,
        '${folderPrefix}_${DateTime.now().millisecondsSinceEpoch}',
      ),
    );
    await saveImagesToDirectory(images: images, directory: exportDir);
    return exportDir.path;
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
