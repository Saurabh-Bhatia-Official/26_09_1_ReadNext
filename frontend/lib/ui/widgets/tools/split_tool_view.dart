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
import '../../../services/pdf/pdf_organizer_service.dart';
import '../../../state/queue_provider.dart';
import 'tool_common.dart';

class _PlanItem {
  final String name;
  final String detail;
  const _PlanItem(this.name, this.detail);
}

class _SplitPlan {
  final List<_PlanItem> items;
  final String? error;
  const _SplitPlan({this.items = const [], this.error});

  bool get isValid => error == null && items.isNotEmpty;
}

class SplitToolView extends ConsumerStatefulWidget {
  const SplitToolView({super.key, this.initialMode});

  /// Optional starting mode (e.g. "extract" when opened from Extract Pages).
  final SplitMode? initialMode;

  @override
  ConsumerState<SplitToolView> createState() => _SplitToolViewState();
}

class _SplitToolViewState extends ConsumerState<SplitToolView> {
  String? _selectedFilePath;
  Uint8List? _fileBytes;
  int _pageCount = 0;
  List<({String title, int pageNumber})> _bookmarks = const [];

  late SplitMode _splitMode;
  final TextEditingController _rangeController = TextEditingController(
    text: '1-2, 3-4',
  );
  final TextEditingController _groupSizeController = TextEditingController(
    text: '2',
  );
  final TextEditingController _extractPagesController = TextEditingController(
    text: '1, 3',
  );
  bool _separateExtracted = false;
  bool _chooseOutputFolder = false;

  bool _isProcessing = false;
  double _progress = 0.0;
  String? _statusMessage;

  List<SplitResultItem> _results = const [];
  String? _outputFolder;
  String _outputNote = '';

  @override
  void initState() {
    super.initState();
    _splitMode = widget.initialMode ?? SplitMode.pageRanges;
    _rangeController.addListener(_onFieldChanged);
    _groupSizeController.addListener(_onFieldChanged);
    _extractPagesController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _rangeController.removeListener(_onFieldChanged);
    _groupSizeController.removeListener(_onFieldChanged);
    _extractPagesController.removeListener(_onFieldChanged);
    _rangeController.dispose();
    _groupSizeController.dispose();
    _extractPagesController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  _SplitPlan _buildPlan() {
    final total = _pageCount;
    if (total < 1) {
      return const _SplitPlan(error: 'Select a PDF file first.');
    }
    switch (_splitMode) {
      case SplitMode.everyPage:
        return _SplitPlan(
          items: [
            for (int page = 1; page <= total; page++)
              _PlanItem('Page_$page.pdf', 'Page $page'),
          ],
        );
      case SplitMode.pageRanges:
        final groups = PdfOrganizerService.parsePageRangeString(
          _rangeController.text,
          total,
        );
        if (groups.isEmpty) {
          return _SplitPlan(
            error:
                'Enter at least one valid page range between 1 and $total (e.g. 1-2, 3-4).',
          );
        }
        return _SplitPlan(
          items: [
            for (int i = 0; i < groups.length; i++)
              _PlanItem(
                'Range_${i + 1}_pages_${groups[i].first}-${groups[i].last}.pdf',
                'Pages ${groups[i].first}–${groups[i].last} (${groups[i].length} page${groups[i].length == 1 ? '' : 's'})',
              ),
          ],
        );
      case SplitMode.equalGroups:
        final size = int.tryParse(_groupSizeController.text.trim());
        if (size == null || size < 1) {
          return const _SplitPlan(
            error: 'Pages per file must be a whole number greater than zero.',
          );
        }
        final items = <_PlanItem>[];
        int group = 1;
        for (int start = 1; start <= total; start += size) {
          final end = (start + size - 1) > total ? total : start + size - 1;
          items.add(
            _PlanItem(
              'Part_${group}_pages_${start}_to_$end.pdf',
              'Pages $start–$end (${end - start + 1} page${end - start == 0 ? '' : 's'})',
            ),
          );
          group++;
        }
        return _SplitPlan(items: items);
      case SplitMode.extractPages:
        final pages = PdfOrganizerService.parsePageList(
          _extractPagesController.text,
          total,
        );
        if (pages.isEmpty) {
          return _SplitPlan(
            error: 'Enter page numbers between 1 and $total (e.g. 1, 3, 5-7).',
          );
        }
        if (_separateExtracted) {
          return _SplitPlan(
            items: [
              for (final page in pages)
                _PlanItem('Extracted_Page_$page.pdf', 'Page $page'),
            ],
          );
        }
        return _SplitPlan(
          items: [
            _PlanItem(
              'Extracted_Pages.pdf',
              'Pages ${pages.join(', ')} combined into one PDF (${pages.length} page${pages.length == 1 ? '' : 's'})',
            ),
          ],
        );
      case SplitMode.bookmarks:
        if (_bookmarks.isEmpty) {
          return const _SplitPlan(
            error:
                'No bookmarks or table of contents were found in this PDF. Use page ranges instead.',
          );
        }
        final clean = <({String title, int pageNumber})>[];
        final used = <int>{};
        for (final b in _bookmarks) {
          final page = b.pageNumber.clamp(1, total);
          if (used.add(page)) clean.add((title: b.title, pageNumber: page));
        }
        clean.sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
        final items = <_PlanItem>[];
        int part = 1;
        final firstPage = clean.first.pageNumber;
        if (firstPage > 1) {
          items.add(
            _PlanItem(
              'Part_${part}_Front_Matter_pages_1-${firstPage - 1}.pdf',
              'Front matter · pages 1–${firstPage - 1}',
            ),
          );
          part++;
        }
        for (int i = 0; i < clean.length; i++) {
          final start = clean[i].pageNumber;
          final end = i + 1 < clean.length
              ? clean[i + 1].pageNumber - 1
              : total;
          if (end < start) continue;
          final safeTitle = clean[i].title
              .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
              .trim();
          final label = safeTitle.isEmpty
              ? 'Bookmark'
              : (safeTitle.length > 32
                    ? safeTitle.substring(0, 32).trim()
                    : safeTitle);
          items.add(
            _PlanItem(
              'Part_${part}_${label}_pages_$start-$end.pdf',
              '“${clean[i].title}” · pages $start–$end',
            ),
          );
          part++;
        }
        return _SplitPlan(items: items);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = _buildPlan();

    return ToolScaffold(
      title: 'Split PDF',
      subtitle:
          'Split a PDF by page ranges, equal groups, every single page, bookmarks, or extract only the pages you need.',
      icon: Icons.call_split_rounded,
      accent: const Color(0xFF00897B),
      children: [
        ToolFilePickerCard(
          fileName: _selectedFilePath == null
              ? null
              : FileService.getFileName(_selectedFilePath!),
          meta: _selectedFilePath == null
              ? null
              : '$_pageCount page(s) · ${_bookmarks.length} bookmark(s) · $_selectedFilePath',
          placeholder: 'Choose a PDF file to split into separate documents',
          buttonLabel: 'Select PDF',
          icon: Icons.call_split_rounded,
          accent: const Color(0xFF00897B),
          enabled: !_isProcessing,
          onPick: _pickPdf,
        ),

        if (_selectedFilePath != null) ...[
          ToolSectionCard(
            title: 'Choose split method',
            icon: Icons.tune_rounded,
            child: RadioGroup<SplitMode>(
              groupValue: _splitMode,
              onChanged: (value) {
                if (value != null && !_isProcessing) {
                  setState(() => _splitMode = value);
                }
              },
              child: Column(
                children: [
                  _buildModeTile(
                    mode: SplitMode.pageRanges,
                    icon: Icons.segment_rounded,
                    title: 'Split by page ranges',
                    subtitle:
                        'Each range becomes its own PDF · example: 1-2, 3-4, 5-8',
                    child: TextField(
                      controller: _rangeController,
                      enabled: !_isProcessing,
                      decoration: InputDecoration(
                        labelText: 'Page ranges (comma separated)',
                        hintText: 'e.g. 1-2, 3-5, 6-8',
                        helperText: 'Valid pages: 1–$_pageCount',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.tag_rounded),
                      ),
                    ),
                  ),
                  _buildModeTile(
                    mode: SplitMode.equalGroups,
                    icon: Icons.view_agenda_outlined,
                    title: 'Split into equal groups',
                    subtitle: 'Fixed number of pages per output file',
                    child: TextField(
                      controller: _groupSizeController,
                      enabled: !_isProcessing,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Pages per file',
                        hintText: 'e.g. 2',
                        helperText:
                            'Pages 1–$_pageCount will be grouped evenly',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.layers_outlined),
                      ),
                    ),
                  ),
                  _buildModeTile(
                    mode: SplitMode.everyPage,
                    icon: Icons.file_present_outlined,
                    title: 'Split every page into a single PDF',
                    subtitle:
                        'Outputs $_pageCount separate single-page documents',
                  ),
                  _buildModeTile(
                    mode: SplitMode.extractPages,
                    icon: Icons.low_priority_rounded,
                    title: 'Extract selected pages',
                    subtitle:
                        'Example: 1, 3, 5-7 — keep as one PDF or save each page separately',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _extractPagesController,
                          enabled: !_isProcessing,
                          decoration: InputDecoration(
                            labelText: 'Pages to extract',
                            hintText: 'e.g. 1, 3, 5-7',
                            helperText: 'Valid pages: 1–$_pageCount',
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.checklist_rounded),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text(
                            'Save each extracted page as a separate PDF',
                            style: TextStyle(fontSize: 13),
                          ),
                          subtitle: const Text(
                            'Off: combine the selected pages into one PDF',
                            style: TextStyle(fontSize: 11),
                          ),
                          value: _separateExtracted,
                          onChanged: _isProcessing
                              ? null
                              : (v) => setState(() => _separateExtracted = v),
                        ),
                      ],
                    ),
                  ),
                  _buildModeTile(
                    mode: SplitMode.bookmarks,
                    icon: Icons.bookmarks_outlined,
                    title: 'Split by bookmarks / outline',
                    subtitle: _bookmarks.isEmpty
                        ? 'No bookmarks detected in this PDF'
                        : 'Creates one PDF per bookmark section (${_bookmarks.length} bookmark${_bookmarks.length == 1 ? '' : 's'} found)',
                    child: _bookmarks.isEmpty
                        ? null
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final b in _bookmarks.take(10))
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: const Icon(
                                      Icons.bookmark_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      'p.${b.pageNumber} · ${b.title}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),

          // Output preview
          ToolSectionCard(
            title: 'Output plan',
            icon: Icons.preview_rounded,
            trailing: plan.isValid
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00897B).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${plan.items.length} file${plan.items.length == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF00897B),
                      ),
                    ),
                  )
                : null,
            child: plan.isValid
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in plan.items.take(8))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.picture_as_pdf_outlined,
                                size: 16,
                                color: Color(0xFF00897B),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  item.detail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (plan.items.length > 8)
                        Text(
                          '+ ${plan.items.length - 8} more file(s)…',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.red,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          plan.error ?? 'Configure the split options above.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),

          ToolSectionCard(
            title: 'Output location',
            icon: Icons.drive_folder_upload_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Choose an output folder before splitting',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Off: saves into Documents › ReadNext_Split_<timestamp>',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: _chooseOutputFolder,
                  onChanged: _isProcessing
                      ? null
                      : (v) => setState(() => _chooseOutputFolder = v),
                ),
                const ToolInfoBanner(
                  text:
                      'All parts are written into a dedicated timestamped folder so your files stay organised and nothing is overwritten.',
                  icon: Icons.folder_copy_outlined,
                  color: Color(0xFF00897B),
                ),
              ],
            ),
          ),

          if (_isProcessing) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                minHeight: 7,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _statusMessage ?? 'Splitting PDF…',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
          ],

          ToolPrimaryButton(
            icon: Icons.call_split_rounded,
            color: const Color(0xFF00897B),
            label: plan.isValid
                ? 'Split into ${plan.items.length} PDF${plan.items.length == 1 ? '' : 's'}'
                : 'Split Document',
            busy: _isProcessing,
            onPressed: plan.isValid ? _handleSplit : null,
          ),

          if (_results.isNotEmpty) ...[
            const SizedBox(height: 16),
            _SplitResultCard(
              results: _results,
              folderPath: _outputFolder ?? 'Browser Downloads',
              note: _outputNote,
              onOpenFolder: () {
                if (!kIsWeb && _outputFolder != null) {
                  FileService.openFileOrFolder(_outputFolder!);
                }
              },
              onOpenPart: (item) {
                if (!kIsWeb && _outputFolder != null) {
                  final file = File(p.join(_outputFolder!, item.title));
                  openPdfInViewer(
                    context,
                    ref,
                    path: file.path,
                    bytes: item.bytes,
                    name: item.title,
                  );
                } else {
                  openPdfInViewer(
                    context,
                    ref,
                    bytes: item.bytes,
                    name: item.title,
                  );
                }
              },
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildModeTile({
    required SplitMode mode,
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? child,
  }) {
    final theme = Theme.of(context);
    final selected = _splitMode == mode;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: selected
            ? const Color(0xFF00897B).withValues(alpha: 0.07)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected
              ? const Color(0xFF00897B).withValues(alpha: 0.55)
              : theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RadioListTile<SplitMode>(
            value: mode,
            enabled: !_isProcessing,
            controlAffinity: ListTileControlAffinity.leading,
            secondary: Icon(
              icon,
              size: 20,
              color: selected
                  ? const Color(0xFF00897B)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
          ),
          if (selected && child != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(52, 0, 14, 12),
              child: child,
            ),
        ],
      ),
    );
  }

  Future<void> _pickPdf() async {
    try {
      final picked = await FileService.pickPdfFileWithData();
      if (picked == null) return;
      final bytes = picked.bytes;
      final count = readPdfPageCount(bytes);
      if (count < 1) {
        throw const FormatException(
          'Could not read any pages from this PDF. It may be corrupted or password protected.',
        );
      }
      final bookmarks = PdfOrganizerService.outlineBookmarks(
        bytes,
        totalPages: count,
      );

      if (!mounted) return;
      setState(() {
        _selectedFilePath = picked.path ?? picked.name;
        _fileBytes = bytes;
        _pageCount = count;
        _bookmarks = bookmarks;
        _results = const [];
        _outputFolder = null;
        if (count >= 2) {
          final mid = (count / 2).ceil();
          _rangeController.text = '1-$mid, ${mid + 1}-$count';
        } else {
          _rangeController.text = '1';
        }
        _extractPagesController.text = '1';
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  Future<void> _handleSplit() async {
    final bytes = _fileBytes;
    if (_selectedFilePath == null || bytes == null) return;
    final plan = _buildPlan();
    if (!plan.isValid) return;

    Directory? outFolder;
    if (!kIsWeb && _chooseOutputFolder) {
      try {
        final picked = await FilePicker.pickDirectory(
          dialogTitle: 'Choose output folder for split PDFs',
        );
        if (picked == null) return;
        final pickedPath = picked.scheme == 'file'
            ? picked.toFilePath()
            : picked.path;
        if (pickedPath.isEmpty) return;
        final stamp = _timestamp();
        outFolder = Directory(p.join(pickedPath, 'ReadNext_Split_$stamp'));
      } catch (e) {
        if (mounted) {
          showToolSnack(
            context,
            'Unable to open folder picker: $e',
            isError: true,
          );
        }
        return;
      }
    }

    setState(() {
      _isProcessing = true;
      _progress = 0.05;
      _statusMessage = 'Preparing split…';
      _results = const [];
      _outputFolder = null;
    });

    final queue = ref.read(queueProvider.notifier);
    final taskId = queue.enqueueTask(
      title: 'Split ${FileService.getFileName(_selectedFilePath!)}',
      operationName: 'Split',
    );
    queue.startProcessing(taskId);

    try {
      List<int>? extractList;
      if (_splitMode == SplitMode.extractPages) {
        extractList = PdfOrganizerService.parsePageList(
          _extractPagesController.text,
          _pageCount,
        );
      }

      final results = await PdfOrganizerService.splitPdf(
        bytes: bytes,
        mode: _splitMode,
        pageRanges: _rangeController.text,
        groupSize: int.tryParse(_groupSizeController.text.trim()),
        pagesToExtract: extractList,
        separateExtracted: _separateExtracted,
        bookmarkPoints: _splitMode == SplitMode.bookmarks ? _bookmarks : null,
        onProgress: (value) {
          final clamped = value.clamp(0.05, 0.9);
          if (mounted) {
            setState(() {
              _progress = clamped;
              _statusMessage = 'Splitting parts: ${(clamped * 100).toInt()}%';
            });
          }
          queue.updateProgress(taskId, clamped);
        },
      );
      if (results.isEmpty) {
        throw StateError('No split output was produced.');
      }

      final totalPages = results.fold<int>(0, (sum, r) => sum + r.pageCount);
      String savedTarget;
      if (kIsWeb) {
        setState(() => _statusMessage = 'Packaging ${results.length} file(s)…');
        if (results.length == 1) {
          savedTarget =
              await FileService.savePdfFile(
                fileName: results.first.title,
                bytes: results.first.bytes,
              ) ??
              results.first.title;
        } else {
          savedTarget =
              await FileService.saveZipArchive(
                zipFileName: 'ReadNext_Split_${_timestamp()}.zip',
                entries: [
                  for (final item in results)
                    (name: item.title, bytes: item.bytes),
                ],
                dialogTitle: 'Download Split PDFs (.zip)',
              ) ??
              'SplitArchive.zip';
        }
      } else {
        if (outFolder == null) {
          final appDocDir = await getApplicationDocumentsDirectory();
          outFolder = Directory(
            p.join(appDocDir.path, 'ReadNext_Split_${_timestamp()}'),
          );
        }
        await outFolder.create(recursive: true);

        setState(() => _statusMessage = 'Writing ${results.length} files…');
        for (final item in results) {
          await File(p.join(outFolder.path, item.title)).writeAsBytes(item.bytes);
        }
        savedTarget = outFolder.path;
      }

      queue.completeTask(
        taskId,
        outputPath: savedTarget,
        successMessage:
            'Successfully split into ${results.length} file(s) ($savedTarget)',
      );
      await ActivityLogService.add(
        operation: 'Split PDF',
        title: 'Split ${FileService.getFileName(_selectedFilePath!)}',
        detail:
            '${results.length} file(s) · $totalPages pages · ${_splitMode.name}',
        outputPath: savedTarget,
      );

      if (mounted) {
        setState(() {
          _results = results;
          _outputFolder = savedTarget;
          _outputNote =
              '${results.length} file(s) · $totalPages pages · ${_splitMode.name}';
        });
        showToolSnack(
          context,
          'Split complete — ${results.length} PDF(s) saved ($savedTarget)',
          action: kIsWeb
              ? null
              : SnackBarAction(
                  label: 'Open Folder',
                  onPressed: () => FileService.openFileOrFolder(savedTarget),
                ),
        );
      }
    } catch (e) {
      queue.failTask(taskId, error: e.toString());
      await ActivityLogService.add(
        operation: 'Split PDF',
        title: 'Split ${FileService.getFileName(_selectedFilePath ?? 'PDF')}',
        detail: e.toString(),
        success: false,
      );
      if (mounted) {
        showToolSnack(context, 'Split failed: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _progress = 0.0;
          _statusMessage = null;
        });
      }
    }
  }

  String _timestamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }
}

class _SplitResultCard extends StatelessWidget {
  final List<SplitResultItem> results;
  final String folderPath;
  final String note;
  final VoidCallback onOpenFolder;
  final void Function(SplitResultItem item) onOpenPart;

  const _SplitResultCard({
    required this.results,
    required this.folderPath,
    required this.note,
    required this.onOpenFolder,
    required this.onOpenPart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF00897B).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF00897B).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: Color(0xFF00897B),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Split complete · ${results.length} file(s)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$note\n$folderPath',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: onOpenFolder,
            icon: const Icon(Icons.folder_open_rounded, size: 18),
            label: const Text('Open Output Folder'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in results.take(12))
                ActionChip(
                  avatar: const Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 15,
                    color: Color(0xFF00897B),
                  ),
                  label: Text(
                    '${item.title} (${item.pageCount}p)',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onPressed: () => onOpenPart(item),
                ),
              if (results.length > 12)
                Chip(
                  label: Text('+${results.length - 12} more'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
