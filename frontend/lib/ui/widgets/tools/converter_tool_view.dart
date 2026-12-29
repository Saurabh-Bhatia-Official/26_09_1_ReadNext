import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import '../../../services/activity_log_service.dart';
import '../../../services/file_service.dart';
import '../../../services/pdf/pdf_converter_service.dart';
import '../../../services/pdf/pdf_organizer_service.dart';
import '../../../state/document_provider.dart';
import '../../../state/queue_provider.dart';
import 'tool_common.dart';

class ConverterToolView extends ConsumerStatefulWidget {
  final int initialTabIndex;
  const ConverterToolView({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<ConverterToolView> createState() => _ConverterToolViewState();
}

class _ConverterToolViewState extends ConsumerState<ConverterToolView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // State for PDF to Image
  String? _pdfToImgPath;
  Uint8List? _pdfToImgBytes;
  String _imgFormat = 'png';
  double _imgQualityScale = 2.0;
  final TextEditingController _imgPageRangeController = TextEditingController();
  double _pdfToImgProgress = 0.0;
  bool _isConvertingPdfToImg = false;
  bool _cancelPdfToImgRequested = false;
  List<ConvertedImage> _convertedImages = const [];
  String? _imagesOutputTarget;

  // State for Image to PDF
  final List<PickedPdfFile> _selectedImages = [];
  PdfPagePreset _imgPagePreset = PdfPagePreset.a4;
  PdfPageOrientation _imgOrientation = PdfPageOrientation.auto;
  bool _isConvertingImgToPdf = false;

  // State for PDF to Office
  String? _officePdfPath;
  Uint8List? _officePdfBytes;
  String _officeTarget = 'docx'; // 'docx', 'xlsx', 'pptx'
  bool _isConvertingOffice = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final docState = ref.read(documentProvider);
      if (docState.currentBytes != null) {
        if (mounted) {
          setState(() {
            _officePdfBytes ??= docState.currentBytes;
            _officePdfPath ??= docState.currentPath ?? docState.metadata.title;
            _pdfToImgBytes ??= docState.currentBytes;
            _pdfToImgPath ??= docState.currentPath ?? docState.metadata.title;
          });
        }
      } else if (!kIsWeb &&
          docState.currentPath != null &&
          File(docState.currentPath!).existsSync()) {
        if (mounted) {
          setState(() {
            _officePdfPath ??= docState.currentPath;
            _pdfToImgPath ??= docState.currentPath;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _imgPageRangeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Convert Documents & Images'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'PDF to Images', icon: Icon(Icons.image_outlined)),
            Tab(
              text: 'Images to PDF',
              icon: Icon(Icons.picture_as_pdf_outlined),
            ),
            Tab(text: 'PDF to Office', icon: Icon(Icons.description_outlined)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPdfToImagesTab(theme),
          _buildImagesToPdfTab(theme),
          _buildPdfToOfficeTab(theme),
        ],
      ),
    );
  }

  // --- TAB 1: PDF to Images (Free) ---
  Widget _buildPdfToImagesTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.photo_library,
                        color: Colors.deepPurple,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _pdfToImgPath != null
                                ? FileService.getFileName(_pdfToImgPath!)
                                : 'No PDF selected',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _pdfToImgPath != null
                                ? _pdfToImgPath!
                                : 'Extract each PDF page as a high-resolution image',
                            style: TextStyle(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.folder_open),
                      label: Text(
                        _pdfToImgPath == null ? 'Select PDF' : 'Change',
                      ),
                      onPressed: _isConvertingPdfToImg
                          ? null
                          : () async {
                              final picked =
                                  await FileService.pickPdfFileWithData();
                              if (picked != null && mounted) {
                                setState(() {
                                  _pdfToImgPath = picked.path ?? picked.name;
                                  _pdfToImgBytes = picked.bytes;
                                  _convertedImages = const [];
                                  _imagesOutputTarget = null;
                                });
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (_pdfToImgPath != null) ...[
              Text(
                'Image Output Format',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: ['png', 'jpg'].map((fmt) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 12.0),
                    child: ChoiceChip(
                      label: Text(
                        fmt.toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      selected: _imgFormat == fmt,
                      onSelected: _isConvertingPdfToImg
                          ? null
                          : (val) => setState(() => _imgFormat = fmt),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'Resolution Quality',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: const [
                  (label: 'Standard (1x)', scale: 1.0),
                  (label: 'High (2x)', scale: 2.0),
                  (label: 'Print (3x)', scale: 3.0),
                ].map((opt) {
                  return ChoiceChip(
                    label: Text(opt.label),
                    selected: _imgQualityScale == opt.scale,
                    onSelected: _isConvertingPdfToImg
                        ? null
                        : (_) => setState(() => _imgQualityScale = opt.scale),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _imgPageRangeController,
                enabled: !_isConvertingPdfToImg,
                decoration: const InputDecoration(
                  labelText: 'Page Range (optional)',
                  hintText: 'Leave empty for all pages, or e.g. 1-3, 5',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 24),
              if (_isConvertingPdfToImg) ...[
                LinearProgressIndicator(
                  value: _pdfToImgProgress > 0 ? _pdfToImgProgress : null,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Converting pages (${(_pdfToImgProgress * 100).round()}%)...',
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Cancel'),
                      onPressed: () {
                        setState(() => _cancelPdfToImgRequested = true);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.photo_filter),
                label: const Text(
                  'Convert & Save Images',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                onPressed: _isConvertingPdfToImg ? null : _convertPdfToImages,
              ),
              if (_convertedImages.isNotEmpty) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Converted ${_convertedImages.length} page image(s)'
                        '${_imagesOutputTarget != null ? ' · $_imagesOutputTarget' : ' · Not yet saved'}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (_imagesOutputTarget == null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.save_alt, size: 18),
                        label: const Text('Save All'),
                        onPressed: _saveConvertedBatchAgain,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 158,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _convertedImages.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, idx) {
                      final im = _convertedImages[idx];
                      return Column(
                        children: [
                          Container(
                            width: 92,
                            height: 104,
                            decoration: BoxDecoration(
                              border: Border.all(color: theme.dividerColor),
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.white,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Image.memory(
                                im.bytes,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                im.fileName,
                                style: const TextStyle(fontSize: 11),
                              ),
                              IconButton(
                                tooltip: 'Save ${im.fileName}',
                                icon: const Icon(Icons.download_outlined, size: 16),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                                onPressed: () => _saveSingleConvertedImage(im),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  // --- TAB 2: Images to PDF (Free) ---
  Widget _buildImagesToPdfTab(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('Add Images (JPG, PNG, WEBP)'),
                onPressed: _isConvertingImgToPdf ? null : _pickImages,
              ),
              const SizedBox(width: 12),
              if (_selectedImages.isNotEmpty)
                OutlinedButton.icon(
                  icon: const Icon(Icons.clear_all),
                  label: const Text('Clear All'),
                  onPressed: () => setState(() => _selectedImages.clear()),
                ),
              const Spacer(),
              Text(
                '${_selectedImages.length} image(s) selected',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _selectedImages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.collections,
                          size: 56,
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No images added yet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Add images to arrange and compile them into a PDF document',
                        ),
                      ],
                    ),
                  )
                : ReorderableListView.builder(
                    itemCount: _selectedImages.length,
                    onReorderItem: (oldIndex, newIndex) {
                      setState(() {
                        final img = _selectedImages.removeAt(oldIndex);
                        _selectedImages.insert(
                          newIndex.clamp(0, _selectedImages.length),
                          img,
                        );
                      });
                    },
                    itemBuilder: (context, index) {
                      final imgFile = _selectedImages[index];
                      final sizeKb = (imgFile.bytes.length / 1024)
                          .toStringAsFixed(1);
                      return Card(
                        key: ObjectKey(imgFile),
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.memory(
                              imgFile.bytes,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                            ),
                          ),
                          title: Text('${index + 1}. ${imgFile.name}'),
                          subtitle: Text('$sizeKb KB'),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () =>
                                setState(() => _selectedImages.removeAt(index)),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<PdfPagePreset>(
                value: _imgPagePreset,
                items: const [
                  DropdownMenuItem(
                    value: PdfPagePreset.a4,
                    child: Text('Page Size: A4'),
                  ),
                  DropdownMenuItem(
                    value: PdfPagePreset.letter,
                    child: Text('Page Size: Letter'),
                  ),
                  DropdownMenuItem(
                    value: PdfPagePreset.fitToImage,
                    child: Text('Page Size: Fit'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _imgPagePreset = v);
                },
              ),
              DropdownButton<PdfPageOrientation>(
                value: _imgOrientation,
                items: const [
                  DropdownMenuItem(
                    value: PdfPageOrientation.auto,
                    child: Text('Orientation: Auto'),
                  ),
                  DropdownMenuItem(
                    value: PdfPageOrientation.portrait,
                    child: Text('Orientation: Portrait'),
                  ),
                  DropdownMenuItem(
                    value: PdfPageOrientation.landscape,
                    child: Text('Orientation: Landscape'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _imgOrientation = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text(
              'Generate PDF from Images',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            onPressed: (_selectedImages.isNotEmpty && !_isConvertingImgToPdf)
                ? _convertImagesToPdf
                : null,
          ),
        ],
      ),
    );
  }

  // --- TAB 3: PDF to Office (Word, Excel, PPT) ---
  Widget _buildPdfToOfficeTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.document_scanner,
                        color: Colors.blue,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _officePdfPath != null
                                ? FileService.getFileName(_officePdfPath!)
                                : 'No PDF selected',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _officePdfPath != null
                                ? _officePdfPath!
                                : 'Select a PDF document to convert to editable Office files',
                            style: TextStyle(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.folder_open),
                      label: Text(
                        _officePdfPath == null ? 'Select PDF' : 'Change',
                      ),
                      onPressed: () async {
                        final picked = await FileService.pickPdfFileWithData();
                        if (picked != null && mounted) {
                          setState(() {
                            _officePdfPath = picked.path ?? picked.name;
                            _officePdfBytes = picked.bytes;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            Text(
              'Select Office Target Format',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildOfficeFormatCard(
                    id: 'docx',
                    title: 'Word Document',
                    ext: '.docx',
                    subtitle: 'Editable paragraphs, headings & text flow',
                    icon: Icons.article,
                    color: Colors.blue.shade700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildOfficeFormatCard(
                    id: 'xlsx',
                    title: 'Excel Spreadsheet',
                    ext: '.xlsx',
                    subtitle: 'Financial tables, reports & grid data',
                    icon: Icons.table_chart,
                    color: Colors.green.shade700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildOfficeFormatCard(
                    id: 'pptx',
                    title: 'PowerPoint Slide',
                    ext: '.pptx',
                    subtitle: 'Presentation slides with layout graphics',
                    icon: Icons.slideshow,
                    color: Colors.orange.shade800,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            if (_isConvertingOffice) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                'Generating editable ${_officeTarget.toUpperCase()} document...',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
            ],

            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: const Icon(Icons.sync_alt),
              label: Text(
                'Convert to ${_officeTarget.toUpperCase()}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: (_officePdfPath != null && !_isConvertingOffice)
                  ? _handleOfficeConvert
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfficeFormatCard({
    required String id,
    required String title,
    required String ext,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _officeTarget == id;
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _officeTarget = id),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : theme.dividerColor,
            width: isSelected ? 2.5 : 1,
          ),
          color: isSelected ? color.withValues(alpha: 0.08) : theme.cardColor,
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            Text(
              ext,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _convertPdfToImages() async {
    if (_pdfToImgPath == null) return;
    final Uint8List? bytes = _pdfToImgBytes ??
        (!kIsWeb ? await File(_pdfToImgPath!).readAsBytes() : null);
    if (bytes == null) return;

    List<int>? selectedPages;
    final rangeInput = _imgPageRangeController.text.trim();
    if (rangeInput.isNotEmpty) {
      final totalPages = readPdfPageCount(bytes);
      if (totalPages > 0) {
        selectedPages = PdfOrganizerService.parsePageList(
          rangeInput,
          totalPages,
        );
        if (selectedPages.isEmpty) {
          if (mounted) {
            showToolSnack(
              context,
              'Enter valid pages between 1 and $totalPages (e.g. 1-3, 5).',
              isError: true,
            );
          }
          return;
        }
      }
    }

    setState(() {
      _isConvertingPdfToImg = true;
      _cancelPdfToImgRequested = false;
      _pdfToImgProgress = 0.0;
      _convertedImages = const [];
      _imagesOutputTarget = null;
    });

    try {
      final images = await PdfConverterService.pdfToImages(
        pdfBytes: bytes,
        format: _imgFormat,
        pageNumbers: selectedPages,
        qualityScale: _imgQualityScale,
        isCancelled: () => _cancelPdfToImgRequested,
        onProgress: (p) {
          if (mounted) setState(() => _pdfToImgProgress = p);
        },
      );

      final target = await FileService.saveConvertedImages(
        images: [
          for (final img in images) (fileName: img.fileName, bytes: img.bytes),
        ],
        formatExtension: _imgFormat,
      );

      if (mounted) {
        setState(() {
          _convertedImages = images;
          _imagesOutputTarget = target;
        });
      }

      if (target == null) {
        if (mounted) {
          showToolSnack(
            context,
            'Conversion finished (${images.length} image(s)). Save cancelled — use Save All or the download button on any page.',
          );
        }
        return;
      }

      await ActivityLogService.add(
        operation: 'PDF to Images',
        title:
            'Converted ${FileService.getFileName(_pdfToImgPath!)} (${images.length} $_imgFormat)',
        detail: target,
        outputPath: target,
      );

      if (mounted) {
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
        showToolSnack(context, 'PDF to Images failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isConvertingPdfToImg = false);
    }
  }

  Future<void> _saveSingleConvertedImage(ConvertedImage image) async {
    try {
      final saved = await FileService.saveExportFile(
        fileName: image.fileName,
        bytes: image.bytes,
        extension: image.format,
        mimeType: image.format == 'jpg' ? 'image/jpeg' : 'image/png',
        dialogTitle: 'Save ${image.fileName}',
      );
      if (saved != null && mounted) {
        showToolSnack(
          context,
          'Saved ${image.fileName} to $saved',
          action: kIsWeb
              ? null
              : SnackBarAction(
                  label: 'Open Folder',
                  onPressed: () => FileService.openFileOrFolder(saved),
                ),
        );
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Failed to save image: $e', isError: true);
      }
    }
  }

  Future<void> _saveConvertedBatchAgain() async {
    if (_convertedImages.isEmpty) return;
    try {
      final target = await FileService.saveConvertedImages(
        images: [
          for (final img in _convertedImages)
            (fileName: img.fileName, bytes: img.bytes),
        ],
        formatExtension: _imgFormat,
      );
      if (target != null && mounted) {
        setState(() => _imagesOutputTarget = target);
        showToolSnack(
          context,
          'Saved ${_convertedImages.length} image(s) ($target)',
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
        showToolSnack(context, 'Save images failed: $e', isError: true);
      }
    }
  }

  Future<void> _pickImages() async {
    final files = await FileService.pickMultipleImageFilesWithData();
    setState(() {
      for (final f in files) {
        final dup = _selectedImages.any(
          (e) => e.name == f.name && e.bytes.length == f.bytes.length,
        );
        if (!dup) _selectedImages.add(f);
      }
    });
  }

  Future<void> _convertImagesToPdf() async {
    if (_selectedImages.isEmpty) return;
    setState(() => _isConvertingImgToPdf = true);

    try {
      final byteList = _selectedImages.map((e) => e.bytes).toList();

      final pdfBytes = await PdfConverterService.imagesToPdf(
        imageBytesList: byteList,
        pagePreset: _imgPagePreset,
        orientation: _imgOrientation,
      );

      final outName =
          'Photos_Combined_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final savePath = await FileService.savePdfFile(
        fileName: outName,
        bytes: pdfBytes,
        dialogTitle: 'Save Generated PDF',
      );

      if (savePath != null && mounted) {
        await ActivityLogService.add(
          operation: 'Images to PDF',
          title: 'Combined ${_selectedImages.length} image(s)',
          detail: '${_imgPagePreset.name} · ${_imgOrientation.name}',
          outputPath: savePath,
        );
        if (!mounted) return;
        showToolSnack(
          context,
          'PDF saved to $savePath',
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => openPdfInViewer(
              context,
              ref,
              path: kIsWeb ? null : savePath,
              bytes: pdfBytes,
              name: outName,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Images to PDF failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isConvertingImgToPdf = false);
    }
  }

  Future<void> _handleOfficeConvert() async {
    if (_officePdfPath == null) return;
    final Uint8List? bytes = _officePdfBytes ??
        (!kIsWeb ? await File(_officePdfPath!).readAsBytes() : null);
    if (bytes == null) return;

    setState(() => _isConvertingOffice = true);

    final taskId = ref
        .read(queueProvider.notifier)
        .enqueueTask(
          title: 'Convert to ${_officeTarget.toUpperCase()}',
          operationName: 'Convert',
        );
    ref.read(queueProvider.notifier).startProcessing(taskId);

    try {
      final baseName = p.basenameWithoutExtension(_officePdfPath!);

      Uint8List outBytes;
      String extension;
      String mime;

      if (_officeTarget == 'xlsx') {
        outBytes = await PdfConverterService.pdfToExcelXlsx(pdfBytes: bytes);
        extension = 'xlsx';
        mime =
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      } else if (_officeTarget == 'pptx') {
        outBytes = await PdfConverterService.pdfToPowerPointPptx(
          pdfBytes: bytes,
        );
        extension = 'pptx';
        mime =
            'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      } else {
        outBytes = await PdfConverterService.pdfToWordDocx(pdfBytes: bytes);
        extension = 'docx';
        mime =
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      }

      final savePath = await FileService.saveExportFile(
        fileName: '$baseName.$extension',
        bytes: outBytes,
        extension: extension,
        mimeType: mime,
        dialogTitle: 'Save ${_officeTarget.toUpperCase()} Document',
      );

      if (savePath != null) {
        ref
            .read(queueProvider.notifier)
            .completeTask(
              taskId,
              outputPath: savePath,
              successMessage: 'Converted to $extension successfully.',
            );
        await ActivityLogService.add(
          operation: 'PDF to ${extension.toUpperCase()}',
          title: 'Converted $baseName.pdf → $baseName.$extension',
          detail: '${(outBytes.length / 1024).toStringAsFixed(1)} KB',
          outputPath: savePath,
        );
        if (mounted) {
          showToolSnack(
            context,
            'Exported $extension document to $savePath',
            action: kIsWeb
                ? null
                : SnackBarAction(
                    label: 'Open',
                    onPressed: () => FileService.openFileOrFolder(savePath),
                  ),
          );
        }
      } else {
        ref.read(queueProvider.notifier).cancelTask(taskId);
      }
    } catch (e) {
      ref.read(queueProvider.notifier).failTask(taskId, error: e.toString());
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Conversion failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isConvertingOffice = false);
    }
  }
}
