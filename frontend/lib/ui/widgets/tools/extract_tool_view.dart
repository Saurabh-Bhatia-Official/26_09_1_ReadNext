import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../services/activity_log_service.dart';
import '../../../services/file_service.dart';
import '../../../services/pdf/pdf_converter_service.dart';
import '../../../services/pdf/pdf_organizer_service.dart';
import 'tool_common.dart';

class ExtractToolView extends ConsumerStatefulWidget {
  const ExtractToolView({super.key});

  @override
  ConsumerState<ExtractToolView> createState() => _ExtractToolViewState();
}

class _ExtractToolViewState extends ConsumerState<ExtractToolView> {
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  final TextEditingController _pagesController = TextEditingController(text: '1');
  bool _separatePages = false;
  bool _extracting = false;
  bool _imageFormatPng = true;

  // Results
  List<SplitResultItem> _pageResults = const [];
  String? _pagesFolder;
  List<ConvertedImage> _images = const [];
  String? _imagesFolder;

  @override
  void dispose() {
    _pagesController.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    try {
      final picked = await FileService.pickPdfFileWithData();
      if (picked == null) return;
      final bytes = picked.bytes;
      final count = readPdfPageCount(bytes);
      if (count < 1) {
        throw const FormatException('Could not read any pages from this PDF.');
      }
      if (!mounted) return;
      setState(() {
        _path = picked.path ?? picked.name;
        _bytes = bytes;
        _pageCount = count;
        _pagesController.text = '1';
        _pageResults = const [];
        _pagesFolder = null;
        _images = const [];
        _imagesFolder = null;
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  Future<void> _extractPages() async {
    final bytes = _bytes;
    if (bytes == null || _extracting) return;
    final pages = PdfOrganizerService.parsePageList(
      _pagesController.text,
      _pageCount,
    );
    if (pages.isEmpty) {
      showToolSnack(
        context,
        'Enter valid pages between 1 and $_pageCount (e.g. 1, 3, 5-7).',
        isError: true,
      );
      return;
    }

    setState(() {
      _extracting = true;
      _pageResults = const [];
      _pagesFolder = null;
    });
    try {
      final results = await PdfOrganizerService.splitPdf(
        bytes: bytes,
        mode: SplitMode.extractPages,
        pagesToExtract: pages,
        separateExtracted: _separatePages,
      );

      if (results.length == 1 && !_separatePages) {
        if (!mounted) return;
        final item = results.first;
        await saveToolOutput(
          ref: ref,
          context: context,
          bytes: item.bytes,
          fileName: 'Extracted_Pages_${pages.first}-${pages.last}.pdf',
          extension: 'pdf',
          mimeType: 'application/pdf',
          operation: 'Extract Pages',
          title: 'Extracted ${pages.length} page(s)',
          detail: 'Pages ${pages.join(', ')}',
        );
        if (mounted) setState(() => _pageResults = results);
      } else {
        final String target;
        if (kIsWeb) {
          target =
              await FileService.saveZipArchive(
                zipFileName:
                    'ReadNext_Extracted_${DateTime.now().millisecondsSinceEpoch}.zip',
                entries: [
                  for (final item in results)
                    (name: item.title, bytes: item.bytes),
                ],
                dialogTitle: 'Download Extracted PDFs (.zip)',
              ) ??
              'Extracted.zip';
        } else {
          final stamp = DateTime.now().millisecondsSinceEpoch;
          final docDir = await getApplicationDocumentsDirectory();
          final folder = Directory(
            p.join(docDir.path, 'ReadNext_Extracted_$stamp'),
          );
          await folder.create(recursive: true);
          for (final item in results) {
            await File(p.join(folder.path, item.title)).writeAsBytes(item.bytes);
          }
          target = folder.path;
        }
        await ActivityLogService.add(
          operation: 'Extract Pages',
          title: 'Extracted ${results.length} file(s)',
          detail: 'Pages ${pages.join(', ')}',
          outputPath: target,
        );
        if (mounted) {
          setState(() {
            _pageResults = results;
            _pagesFolder = target;
          });
          showToolSnack(
            context,
            'Extracted ${results.length} file(s) ($target)',
            action: kIsWeb
                ? null
                : SnackBarAction(
                    label: 'Open Folder',
                    onPressed: () => FileService.openFileOrFolder(target),
                  ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Extract failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _extracting = false);
    }
  }

  Future<void> _extractImages() async {
    final bytes = _bytes;
    if (bytes == null || _extracting) return;
    final pages = PdfOrganizerService.parsePageList(
      _pagesController.text,
      _pageCount,
    );
    if (pages.isEmpty) {
      showToolSnack(
        context,
        'Enter valid pages between 1 and $_pageCount (e.g. 1, 3, 5-7).',
        isError: true,
      );
      return;
    }
    setState(() {
      _extracting = true;
      _images = const [];
      _imagesFolder = null;
    });
    try {
      final images = await PdfConverterService.pdfToImages(
        pdfBytes: bytes,
        format: _imageFormatPng ? 'png' : 'jpg',
        pageNumbers: pages,
      );
      if (images.isEmpty) {
        throw StateError('No images were produced from the selected pages.');
      }
      final ext = _imageFormatPng ? 'png' : 'jpg';
      final String target;
      if (kIsWeb) {
        if (images.length == 1) {
          final name =
              'Page_${images.first.pageNumber.toString().padLeft(3, '0')}.$ext';
          target =
              await FileService.saveExportFile(
                fileName: name,
                bytes: images.first.bytes,
                extension: ext,
                mimeType: _imageFormatPng ? 'image/png' : 'image/jpeg',
                dialogTitle: 'Download Extracted Image',
              ) ??
              name;
        } else {
          target =
              await FileService.saveZipArchive(
                zipFileName:
                    'ReadNext_Images_${DateTime.now().millisecondsSinceEpoch}.zip',
                entries: [
                  for (final image in images)
                    (
                      name:
                          'Page_${image.pageNumber.toString().padLeft(3, '0')}.$ext',
                      bytes: image.bytes,
                    ),
                ],
                dialogTitle: 'Download Extracted Images (.zip)',
              ) ??
              'ExtractedImages.zip';
        }
      } else {
        String? folderPath;
        try {
          final picked = await FilePicker.pickDirectory(
            dialogTitle: 'Choose a folder for extracted images',
          );
          final pickedPath = picked == null
              ? null
              : (picked.scheme == 'file' ? picked.toFilePath() : picked.path);
          if (pickedPath != null && pickedPath.isNotEmpty) {
            final stamp = DateTime.now().millisecondsSinceEpoch;
            folderPath = p.join(pickedPath, 'ReadNext_Images_$stamp');
          }
        } catch (_) {}
        if (folderPath == null) {
          final docDir = await getApplicationDocumentsDirectory();
          folderPath = p.join(
            docDir.path,
            'ReadNext_Images_${DateTime.now().millisecondsSinceEpoch}',
          );
        }
        final folder = Directory(folderPath);
        await folder.create(recursive: true);
        for (final image in images) {
          final name =
              'Page_${image.pageNumber.toString().padLeft(3, '0')}.$ext';
          await File(p.join(folder.path, name)).writeAsBytes(image.bytes);
        }
        target = folder.path;
      }
      await ActivityLogService.add(
        operation: 'Extract Images',
        title: 'Extracted ${images.length} image(s)',
        detail: 'Pages ${pages.join(', ')} as $ext',
        outputPath: target,
      );
      if (mounted) {
        setState(() {
          _images = images;
          _imagesFolder = target;
        });
        showToolSnack(
          context,
          'Saved ${images.length} image(s) ($target)',
          action: kIsWeb
              ? null
              : SnackBarAction(
                  label: 'Open Folder',
                  onPressed: () => FileService.openFileOrFolder(target),
                ),
        );
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Image extraction failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _extracting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ToolScaffold(
      title: 'Extract Pages & Images',
      subtitle:
          'Pull selected pages into a new PDF (combined or one file per page) and export page images as PNG or JPG.',
      icon: Icons.file_copy_outlined,
      accent: const Color(0xFF546E7A),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to extract from',
          buttonLabel: 'Select PDF',
          icon: Icons.file_copy_outlined,
          accent: const Color(0xFF546E7A),
          enabled: !_extracting,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Pages to extract',
            icon: Icons.checklist_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _pagesController,
                  enabled: !_extracting,
                  decoration: InputDecoration(
                    labelText: 'Pages',
                    hintText: 'e.g. 1, 3, 5-7',
                    helperText: 'Valid pages: 1–$_pageCount',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.tag_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('All pages'),
                      onPressed: _extracting
                          ? null
                          : () => setState(
                              () => _pagesController.text = '1-$_pageCount',
                            ),
                    ),
                    ActionChip(
                      label: const Text('First page'),
                      onPressed: _extracting
                          ? null
                          : () => setState(() => _pagesController.text = '1'),
                    ),
                    ActionChip(
                      label: Text('Last page ($_pageCount)'),
                      onPressed: _extracting
                          ? null
                          : () => setState(
                              () => _pagesController.text = '$_pageCount',
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Extract as PDF',
            icon: Icons.picture_as_pdf_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Save each page as a separate PDF',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Off: combine selected pages into one PDF',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: _separatePages,
                  onChanged: _extracting
                      ? null
                      : (v) => setState(() => _separatePages = v),
                ),
                const SizedBox(height: 6),
                ToolPrimaryButton(
                  icon: Icons.file_copy_outlined,
                  color: const Color(0xFF546E7A),
                  label: _separatePages
                      ? 'Extract Pages as Separate PDFs'
                      : 'Extract Pages into One PDF',
                  busy: _extracting,
                  onPressed: _extractPages,
                ),
                if (_pageResults.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  if (_pagesFolder != null) ...[
                    Text(
                      '${_pageResults.length} PDF(s) saved to $_pagesFolder',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            FileService.openFileOrFolder(_pagesFolder!),
                        icon: const Icon(Icons.folder_open_rounded, size: 18),
                        label: const Text('Open Output Folder'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Extract as Images',
            icon: Icons.photo_library_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('PNG (lossless)'),
                      selected: _imageFormatPng,
                      onSelected: _extracting
                          ? null
                          : (_) => setState(() => _imageFormatPng = true),
                    ),
                    ChoiceChip(
                      label: const Text('JPG (smaller)'),
                      selected: !_imageFormatPng,
                      onSelected: _extracting
                          ? null
                          : (_) => setState(() => _imageFormatPng = false),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: _extracting ? null : _extractImages,
                  icon: _extracting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.image_outlined),
                  label: Text(
                    _imageFormatPng
                        ? 'Convert Pages to PNG Images'
                        : 'Convert Pages to JPG Images',
                  ),
                ),
                if (_images.isNotEmpty && _imagesFolder != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${_images.length} image(s) saved to $_imagesFolder',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          FileService.openFileOrFolder(_imagesFolder!),
                      icon: const Icon(Icons.folder_open_rounded, size: 18),
                      label: const Text('Open Images Folder'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
