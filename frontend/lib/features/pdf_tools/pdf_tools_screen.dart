import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/local_storage/file_storage.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';

enum PdfToolKind {
  merge(20, 'Merge PDF', Icons.call_merge_rounded),
  split(21, 'Split PDF', Icons.call_split_rounded),
  compress(22, 'Compress PDF', Icons.compress_rounded),
  rotate(23, 'Rotate PDF', Icons.rotate_right_rounded),
  extract(24, 'Extract Pages & Images', Icons.collections_outlined),
  reorderDelete(25, 'Delete / Reorder Pages', Icons.reorder_rounded),
  watermark(26, 'Watermark', Icons.branding_watermark_outlined),
  headerFooter(
    27,
    'Page Numbers & Header/Footer',
    Icons.format_list_numbered_rounded,
  ),
  imagesToPdf(28, 'Images to PDF', Icons.picture_as_pdf_rounded),
  pdfToImages(29, 'PDF to Images', Icons.image_outlined),
  passwordProtect(30, 'Password Protect & Unlock', Icons.lock_outline_rounded),
  permissions(
    31,
    'Permissions & Encryption',
    Icons.enhanced_encryption_outlined,
  ),
  history(35, 'PDF Export & History', Icons.receipt_long_outlined);

  const PdfToolKind(this.moduleNumber, this.title, this.icon);
  final int moduleNumber;
  final String title;
  final IconData icon;
}

class PdfToolsScreen extends ConsumerStatefulWidget {
  const PdfToolsScreen({
    super.key,
    this.initialTool = PdfToolKind.merge,
    this.onOpenDocument,
  });

  final PdfToolKind initialTool;
  final void Function(DocumentModel doc)? onOpenDocument;

  @override
  ConsumerState<PdfToolsScreen> createState() => _PdfToolsScreenState();
}

class _PdfToolsScreenState extends ConsumerState<PdfToolsScreen> {
  late PdfToolKind _selectedTool;
  bool _running = false;
  String? _statusMessage;

  // Tool parameters
  final List<DocumentModel> _mergeSelection = [];
  DocumentModel? _targetDoc;
  final _rangesCtrl = TextEditingController(text: '1');
  String _compressPreset = 'medium';
  int _rotateDegrees = 90;
  final _rotatePagesCtrl = TextEditingController(text: 'all');
  List<int> _pageOrder = [];
  final _watermarkCtrl = TextEditingController(text: 'CONFIDENTIAL');
  String _watermarkPos = 'diagonal';
  double _watermarkOpacity = 0.25;
  double _watermarkSize = 40;
  final _headerCtrl = TextEditingController();
  final _footerCtrl = TextEditingController(text: 'ReadNext');
  bool _includePageNumbers = true;
  String _numberPos = 'bottom-right';
  final List<({String name, Uint8List bytes})> _pickedImages = [];
  String _imgPageSize = 'a4';
  String _exportImgFormat = 'png';
  int _exportImgQuality = 90;
  final _userPwdCtrl = TextEditingController();
  final _ownerPwdCtrl = TextEditingController();
  bool _allowPrint = true;
  bool _allowCopy = true;
  bool _allowModify = false;

  @override
  void initState() {
    super.initState();
    _selectedTool = widget.initialTool;
  }

  @override
  void didUpdateWidget(covariant PdfToolsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTool != widget.initialTool) {
      _selectedTool = widget.initialTool;
    }
  }

  @override
  void dispose() {
    _rangesCtrl.dispose();
    _rotatePagesCtrl.dispose();
    _watermarkCtrl.dispose();
    _headerCtrl.dispose();
    _footerCtrl.dispose();
    _userPwdCtrl.dispose();
    _ownerPwdCtrl.dispose();
    super.dispose();
  }

  void _selectTargetDoc(DocumentModel doc) {
    setState(() {
      _targetDoc = doc;
      _pageOrder = List.generate(doc.pageCount, (i) => i + 1);
      _rangesCtrl.text = doc.pageCount > 1
          ? '1-${(doc.pageCount / 2).ceil()}, ${(doc.pageCount / 2).ceil() + 1}-${doc.pageCount}'
          : '1';
      _statusMessage = null;
    });
  }

  Future<DocumentModel> _saveResultToLibrary({
    required String fileName,
    required Uint8List bytes,
    required String opType,
    required String summary,
    required int durationMs,
  }) async {
    final user = ref.read(authProvider).user!;
    final inspected = await ref
        .read(pdfEngineProvider)
        .inspectPdf(
          bytes,
          password: _userPwdCtrl.text.isEmpty ? null : _userPwdCtrl.text,
        );
    final saved = await ref
        .read(libraryRepoProvider)
        .importPdfBytes(
          userId: user.id,
          fileName: fileName,
          bytes: bytes,
          pageCount: inspected.pageCount,
          extractedText: inspected.extractedText,
          isEncrypted: inspected.isEncrypted,
          hasPassword: inspected.isEncrypted,
        );
    await ref
        .read(libraryRepoProvider)
        .recordOperation(
          userId: user.id,
          documentId: saved.id,
          operationType: opType,
          inputSummary: summary,
          outputPath: saved.localPath,
          outputSize: bytes.length,
          durationMs: durationMs,
        );
    await ref.read(libraryProvider.notifier).reload();
    return saved;
  }

  Future<void> _runWithTiming(
    Future<void> Function(Stopwatch sw) action,
  ) async {
    setState(() {
      _running = true;
      _statusMessage = null;
    });
    final sw = Stopwatch()..start();
    try {
      await action(sw);
    } catch (e) {
      if (mounted) {
        setState(
          () => _statusMessage =
              'Error: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      sw.stop();
      if (mounted) setState(() => _running = false);
    }
  }

  List<int> _parsePageIndices(String spec, int maxPages) {
    if (maxPages < 1) {
      throw const FormatException('The PDF has no readable pages.');
    }
    final clean = spec.trim().toLowerCase();
    if (clean.isEmpty || clean == 'all') {
      return List.generate(maxPages, (i) => i + 1);
    }
    final result = <int>[];
    for (final token in clean.split(',')) {
      final t = token.trim();
      if (t.contains('-')) {
        final parts = t.split('-');
        if (parts.length != 2) {
          throw FormatException('Invalid page range "$t".');
        }
        final a = int.tryParse(parts[0].trim());
        final b = int.tryParse(parts[1].trim());
        if (a == null || b == null || a < 1 || b < a || b > maxPages) {
          throw FormatException(
            'Invalid page range "$t" (document has $maxPages pages).',
          );
        }
        for (int p = a; p <= b; p++) {
          result.add(p);
        }
      } else {
        final p = int.tryParse(t);
        if (p == null || p < 1 || p > maxPages) {
          throw FormatException(
            'Invalid page number "$t" (document has $maxPages pages).',
          );
        }
        result.add(p);
      }
    }
    if (result.isEmpty) {
      throw const FormatException('Select at least one valid page.');
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final docs = lib.documents;
    if (docs.isEmpty) {
      _targetDoc = null;
      _pageOrder = [];
    } else if (_targetDoc == null || !docs.any((d) => d.id == _targetDoc!.id)) {
      _targetDoc = docs.first;
      _pageOrder = List.generate(_targetDoc!.pageCount, (i) => i + 1);
    } else {
      _targetDoc = docs.firstWhere((d) => d.id == _targetDoc!.id);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final wide = w >= 860;
        final toolSelector = _buildToolSelector(context, wide);
        final workspace = _buildToolWorkspace(context, docs, lib.operations);

        return Padding(
          padding: EdgeInsets.all(w < 600 ? 12 : 20),
          child: MaxWidthContainer(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 270, child: toolSelector),
                      const SizedBox(width: 16),
                      Expanded(child: workspace),
                    ],
                  )
                : Column(
                    children: [
                      toolSelector,
                      const SizedBox(height: 12),
                      Expanded(child: workspace),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildToolSelector(BuildContext context, bool wide) {
    if (!wide) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: PdfToolKind.values
              .map(
                (t) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(t.icon, size: 16),
                    label: Text('${t.moduleNumber}. ${t.title}'),
                    selected: _selectedTool == t,
                    onSelected: (_) => setState(() {
                      _selectedTool = t;
                      _statusMessage = null;
                    }),
                  ),
                ),
              )
              .toList(),
        ),
      );
    }

    return Card(
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: PdfToolKind.values.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final t = PdfToolKind.values[i];
          final selected = _selectedTool == t;
          return ListTile(
            selected: selected,
            leading: Icon(t.icon, size: 20),
            title: Text(
              '${t.moduleNumber.toString().padLeft(2, '0')}. ${t.title}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () => setState(() {
              _selectedTool = t;
              _statusMessage = null;
            }),
          );
        },
      ),
    );
  }

  Widget _buildToolWorkspace(
    BuildContext context,
    List<DocumentModel> docs,
    List<OperationHistoryModel> operations,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_selectedTool.icon, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Module ${_selectedTool.moduleNumber.toString().padLeft(2, '0')} — ${_selectedTool.title}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            if (_selectedTool != PdfToolKind.merge &&
                _selectedTool != PdfToolKind.imagesToPdf &&
                _selectedTool != PdfToolKind.history) ...[
              DropdownButtonFormField<String>(
                initialValue: docs.any((d) => d.id == _targetDoc?.id)
                    ? _targetDoc?.id
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Select Source PDF',
                ),
                items: docs
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          '${d.title} (${d.pageCount} pages, ${(d.fileSize / 1024).toStringAsFixed(1)} KB)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  final match = docs.where((d) => d.id == id).firstOrNull;
                  if (match != null) _selectTargetDoc(match);
                },
              ),
              const SizedBox(height: 16),
            ],
            _buildSpecificToolControls(context, docs, operations),
            if (_running) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _statusMessage!.startsWith('Error')
                      ? cs.errorContainer
                      : cs.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(_statusMessage!),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSpecificToolControls(
    BuildContext context,
    List<DocumentModel> docs,
    List<OperationHistoryModel> operations,
  ) {
    final engine = ref.read(pdfEngineProvider);
    final user = ref.read(authProvider).user;

    switch (_selectedTool) {
      case PdfToolKind.merge:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select 2 or more PDFs from your library and arrange merge order:',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: docs
                  .map(
                    (d) => FilterChip(
                      label: Text(d.title),
                      selected: _mergeSelection.any((m) => m.id == d.id),
                      onSelected: (sel) {
                        setState(() {
                          if (sel) {
                            _mergeSelection.add(d);
                          } else {
                            _mergeSelection.removeWhere((m) => m.id == d.id);
                          }
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
            if (_mergeSelection.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...List.generate(_mergeSelection.length, (i) {
                final item = _mergeSelection[i];
                return ListTile(
                  dense: true,
                  leading: Text('#${i + 1}'),
                  title: Text(item.title),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                        onPressed: i > 0
                            ? () => setState(() {
                                final x = _mergeSelection.removeAt(i);
                                _mergeSelection.insert(i - 1, x);
                              })
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_downward_rounded,
                          size: 18,
                        ),
                        onPressed: i < _mergeSelection.length - 1
                            ? () => setState(() {
                                final x = _mergeSelection.removeAt(i);
                                _mergeSelection.insert(i + 1, x);
                              })
                            : null,
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _running || _mergeSelection.length < 2
                  ? null
                  : () => _runWithTiming((sw) async {
                      final selectedDocs = List<DocumentModel>.of(
                        _mergeSelection,
                      );
                      final inputs = <Uint8List>[];
                      for (final doc in selectedDocs) {
                        final b = await LocalFileStorage.readBytes(
                          doc.storageKey,
                          localPath: doc.localPath,
                        );
                        if (b == null || b.isEmpty) {
                          throw StateError(
                            'Could not read selected PDF "${doc.title}" from local storage.',
                          );
                        }
                        inputs.add(b);
                      }
                      final merged = await engine.mergePdfs(inputs);
                      final saved = await _saveResultToLibrary(
                        fileName:
                            'Merged_${DateTime.now().millisecondsSinceEpoch}.pdf',
                        bytes: merged,
                        opType: 'MERGE',
                        summary:
                            'Merged ${selectedDocs.length} PDFs (${savedPagesCount(merged)})',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage =
                            'Merged PDF saved to library: "${saved.title}" (${saved.pageCount} pages).',
                      );
                    }),
              icon: const Icon(Icons.call_merge_rounded),
              label: const Text('Merge & Save PDF'),
            ),
          ],
        );

      case PdfToolKind.split:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _rangesCtrl,
              decoration: const InputDecoration(
                labelText:
                    'Page ranges (e.g. "1-2, 3-4" or "all" for single pages)',
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) {
                        throw Exception('Source PDF bytes missing.');
                      }
                      final parts = await engine.splitPdf(
                        bytes,
                        _rangesCtrl.text,
                      );
                      for (int i = 0; i < parts.length; i++) {
                        await _saveResultToLibrary(
                          fileName: '${_targetDoc!.title}_part_${i + 1}.pdf',
                          bytes: parts[i],
                          opType: 'SPLIT',
                          summary:
                              'Split ${_targetDoc!.title} part ${i + 1}/${parts.length}',
                          durationMs: sw.elapsedMilliseconds,
                        );
                      }
                      setState(
                        () => _statusMessage =
                            'Created ${parts.length} split PDF files in your library.',
                      );
                    }),
              icon: const Icon(Icons.call_split_rounded),
              label: const Text('Split & Save Output PDFs'),
            ),
          ],
        );

      case PdfToolKind.compress:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'low', label: Text('Low (High Quality)')),
                ButtonSegment(value: 'medium', label: Text('Balanced')),
                ButtonSegment(value: 'high', label: Text('High Compression')),
              ],
              selected: {_compressPreset},
              onSelectionChanged: (s) =>
                  setState(() => _compressPreset = s.first),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('Source PDF missing.');
                      final compressed = await engine.compressPdf(
                        bytes,
                        preset: _compressPreset,
                      );
                      await _saveResultToLibrary(
                        fileName: '${_targetDoc!.title}_compressed.pdf',
                        bytes: compressed,
                        opType: 'COMPRESS',
                        summary:
                            'Compressed ${_targetDoc!.title}: ${(bytes.length / 1024).toStringAsFixed(1)} KB → ${(compressed.length / 1024).toStringAsFixed(1)} KB',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage =
                            'Compressed: ${(bytes.length / 1024).toStringAsFixed(1)} KB → ${(compressed.length / 1024).toStringAsFixed(1)} KB.',
                      );
                    }),
              icon: const Icon(Icons.compress_rounded),
              label: const Text('Compress & Save PDF'),
            ),
          ],
        );

      case PdfToolKind.rotate:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _rotatePagesCtrl,
              decoration: const InputDecoration(
                labelText: 'Pages to rotate (e.g. "all", "1", "1-3")',
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 90, label: Text('90° CW')),
                ButtonSegment(value: 180, label: Text('180°')),
                ButtonSegment(value: 270, label: Text('270° CCW')),
              ],
              selected: {_rotateDegrees},
              onSelectionChanged: (s) =>
                  setState(() => _rotateDegrees = s.first),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('Source PDF missing.');
                      final pages = _parsePageIndices(
                        _rotatePagesCtrl.text,
                        _targetDoc!.pageCount,
                      );
                      final rotated = await engine.rotatePages(
                        bytes,
                        pages,
                        _rotateDegrees,
                      );
                      await _saveResultToLibrary(
                        fileName: '${_targetDoc!.title}_rotated.pdf',
                        bytes: rotated,
                        opType: 'ROTATE',
                        summary:
                            'Rotated ${_targetDoc!.title} ($_rotateDegrees°)',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage = 'Rotated PDF saved to library.',
                      );
                    }),
              icon: const Icon(Icons.rotate_right_rounded),
              label: const Text('Apply Rotation & Save'),
            ),
          ],
        );

      case PdfToolKind.extract:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _rangesCtrl,
              decoration: const InputDecoration(
                labelText: 'Pages to extract (e.g. "1, 2-3")',
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: _running || _targetDoc == null
                      ? null
                      : () => _runWithTiming((sw) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) {
                            throw Exception('Source PDF missing.');
                          }
                          final pages = _parsePageIndices(
                            _rangesCtrl.text,
                            _targetDoc!.pageCount,
                          );
                          final extracted = await engine.reorderOrExtractPages(
                            bytes,
                            pages,
                          );
                          await _saveResultToLibrary(
                            fileName: '${_targetDoc!.title}_extracted.pdf',
                            bytes: extracted,
                            opType: 'EXTRACT_PAGES',
                            summary:
                                'Extracted ${pages.length} pages from ${_targetDoc!.title}',
                            durationMs: sw.elapsedMilliseconds,
                          );
                          setState(
                            () => _statusMessage =
                                'Extracted ${pages.length} pages into a new PDF.',
                          );
                        }),
                  icon: const Icon(Icons.content_cut_rounded),
                  label: const Text('Extract Selected Pages'),
                ),
                OutlinedButton.icon(
                  onPressed: _running || _targetDoc == null
                      ? null
                      : () => _runWithTiming((sw) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) {
                            throw Exception('Source PDF missing.');
                          }
                          final pages = _parsePageIndices(
                            _rangesCtrl.text,
                            _targetDoc!.pageCount,
                          );
                          final imgs = await engine.pdfToImages(
                            bytes,
                            format: 'png',
                            selectedPages: pages,
                          );
                          final archive = Archive();
                          for (final item in imgs) {
                            archive.addFile(
                              ArchiveFile(
                                'page_${item.pageNumber}.png',
                                item.bytes.length,
                                item.bytes,
                              ),
                            );
                          }
                          final zipBytes = Uint8List.fromList(
                            ZipEncoder().encode(archive),
                          );
                          final outPath =
                              await LocalFileStorage.resolveExportPath(
                                '${_targetDoc!.title}_images.zip',
                              );
                          if (!kIsWeb) {
                            await File(outPath).writeAsBytes(zipBytes);
                          }
                          await ref
                              .read(libraryRepoProvider)
                              .recordOperation(
                                userId: user!.id,
                                documentId: _targetDoc!.id,
                                operationType: 'EXTRACT_IMAGES',
                                inputSummary:
                                    'Extracted ${imgs.length} page images as ZIP',
                                outputPath: outPath,
                                outputSize: zipBytes.length,
                                durationMs: sw.elapsedMilliseconds,
                              );
                          await ref.read(libraryProvider.notifier).reload();
                          try {
                            await SharePlus.instance.share(
                              ShareParams(
                                files: [
                                  kIsWeb
                                      ? XFile.fromData(
                                          zipBytes,
                                          name:
                                              '${_targetDoc!.title}_images.zip',
                                          mimeType: 'application/zip',
                                        )
                                      : XFile(
                                          outPath,
                                          mimeType: 'application/zip',
                                        ),
                                ],
                              ),
                            );
                          } catch (_) {}
                          setState(
                            () => _statusMessage =
                                'Extracted ${imgs.length} images (saved/shared ZIP).',
                          );
                        }),
                  icon: const Icon(Icons.collections_outlined),
                  label: const Text('Extract Page Images (ZIP)'),
                ),
              ],
            ),
          ],
        );

      case PdfToolKind.reorderDelete:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Reorder or remove pages below, then save the modified PDF:',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(_pageOrder.length, (i) {
                final pageNum = _pageOrder[i];
                return Chip(
                  label: Text('Page $pageNum'),
                  onDeleted: _pageOrder.length > 1
                      ? () => setState(() => _pageOrder.removeAt(i))
                      : null,
                  avatar: i > 0
                      ? InkWell(
                          onTap: () => setState(() {
                            final p = _pageOrder.removeAt(i);
                            _pageOrder.insert(i - 1, p);
                          }),
                          child: const Icon(Icons.arrow_back_rounded, size: 16),
                        )
                      : null,
                );
              }),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null || _pageOrder.isEmpty
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('Source PDF missing.');
                      final updated = await engine.reorderOrExtractPages(
                        bytes,
                        _pageOrder,
                      );
                      await _saveResultToLibrary(
                        fileName: '${_targetDoc!.title}_reordered.pdf',
                        bytes: updated,
                        opType: 'REORDER_DELETE',
                        summary:
                            'Reordered ${_targetDoc!.title} -> ${_pageOrder.join(",")}',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage =
                            'Saved modified PDF (${_pageOrder.length} pages).',
                      );
                    }),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save Reordered PDF'),
            ),
          ],
        );

      case PdfToolKind.watermark:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _watermarkCtrl,
              decoration: const InputDecoration(labelText: 'Watermark text'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _watermarkPos,
              decoration: const InputDecoration(labelText: 'Position'),
              items: const [
                DropdownMenuItem(
                  value: 'diagonal',
                  child: Text('Diagonal Center'),
                ),
                DropdownMenuItem(
                  value: 'center',
                  child: Text('Horizontal Center'),
                ),
                DropdownMenuItem(value: 'top', child: Text('Top')),
                DropdownMenuItem(value: 'bottom', child: Text('Bottom')),
              ],
              onChanged: (v) => setState(() => _watermarkPos = v ?? 'diagonal'),
            ),
            const SizedBox(height: 10),
            Text(
              'Opacity: ${(_watermarkOpacity * 100).round()}% • Size: ${_watermarkSize.round()} pt',
            ),
            Slider(
              min: 0.1,
              max: 0.9,
              value: _watermarkOpacity,
              onChanged: (v) => setState(() => _watermarkOpacity = v),
            ),
            Slider(
              min: 18,
              max: 72,
              value: _watermarkSize,
              onChanged: (v) => setState(() => _watermarkSize = v),
            ),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('Source PDF missing.');
                      final wm = await engine.addWatermark(
                        bytes,
                        text: _watermarkCtrl.text.trim(),
                        opacity: _watermarkOpacity,
                        fontSize: _watermarkSize,
                        position: _watermarkPos,
                      );
                      await _saveResultToLibrary(
                        fileName: '${_targetDoc!.title}_watermarked.pdf',
                        bytes: wm,
                        opType: 'WATERMARK',
                        summary:
                            'Watermarked "${_watermarkCtrl.text}" on ${_targetDoc!.title}',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage =
                            'Watermarked PDF saved to library.',
                      );
                    }),
              icon: const Icon(Icons.branding_watermark_outlined),
              label: const Text('Apply Watermark & Save'),
            ),
          ],
        );

      case PdfToolKind.headerFooter:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _headerCtrl,
              decoration: const InputDecoration(
                labelText: 'Header text (optional)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _footerCtrl,
              decoration: const InputDecoration(
                labelText: 'Footer text (optional)',
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include Page Numbers (Page X of Y)'),
              value: _includePageNumbers,
              onChanged: (v) => setState(() => _includePageNumbers = v),
            ),
            DropdownButtonFormField<String>(
              initialValue: _numberPos,
              decoration: const InputDecoration(
                labelText: 'Page number position',
              ),
              items: const [
                DropdownMenuItem(
                  value: 'bottom-right',
                  child: Text('Bottom Right'),
                ),
                DropdownMenuItem(
                  value: 'bottom-center',
                  child: Text('Bottom Center'),
                ),
                DropdownMenuItem(
                  value: 'bottom-left',
                  child: Text('Bottom Left'),
                ),
                DropdownMenuItem(value: 'top-right', child: Text('Top Right')),
              ],
              onChanged: (v) =>
                  setState(() => _numberPos = v ?? 'bottom-right'),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('Source PDF missing.');
                      final out = await engine.addPageNumbersAndHeaderFooter(
                        bytes,
                        headerText: _headerCtrl.text,
                        footerText: _footerCtrl.text,
                        includePageNumbers: _includePageNumbers,
                        numberPosition: _numberPos,
                      );
                      await _saveResultToLibrary(
                        fileName: '${_targetDoc!.title}_numbered.pdf',
                        bytes: out,
                        opType: 'HEADER_FOOTER',
                        summary:
                            'Added page numbers/header/footer to ${_targetDoc!.title}',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage = 'Numbered PDF saved to library.',
                      );
                    }),
              icon: const Icon(Icons.format_list_numbered_rounded),
              label: const Text('Apply & Save PDF'),
            ),
          ],
        );

      case PdfToolKind.imagesToPdf:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final files = await FilePicker.pickFiles(
                      type: FileType.image,
                    );
                    if (files.isEmpty) return;
                    for (final f in files) {
                      final b = await f.readAsBytes();
                      _pickedImages.add((name: f.name, bytes: b));
                    }
                    setState(() {});
                  },
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Select Images'),
                ),
                DropdownButton<String>(
                  value: _imgPageSize,
                  items: const [
                    DropdownMenuItem(value: 'a4', child: Text('A4 Page')),
                    DropdownMenuItem(value: 'letter', child: Text('US Letter')),
                    DropdownMenuItem(value: 'fit', child: Text('Fit Image')),
                  ],
                  onChanged: (v) => setState(() => _imgPageSize = v ?? 'a4'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...List.generate(_pickedImages.length, (i) {
              return ListTile(
                dense: true,
                leading: Text('#${i + 1}'),
                title: Text(_pickedImages[i].name),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => setState(() => _pickedImages.removeAt(i)),
                ),
              );
            }),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _running || _pickedImages.isEmpty
                  ? null
                  : () => _runWithTiming((sw) async {
                      final out = await engine.imagesToPdf(
                        _pickedImages.map((e) => e.bytes).toList(),
                        pageSize: _imgPageSize,
                      );
                      await _saveResultToLibrary(
                        fileName:
                            'Images_${DateTime.now().millisecondsSinceEpoch}.pdf',
                        bytes: out,
                        opType: 'IMAGES_TO_PDF',
                        summary:
                            'Converted ${_pickedImages.length} images to PDF',
                        durationMs: sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _statusMessage =
                            'Created PDF from ${_pickedImages.length} images.',
                      );
                    }),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: const Text('Convert Images to PDF'),
            ),
          ],
        );

      case PdfToolKind.pdfToImages:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'png', label: Text('PNG (Lossless)')),
                ButtonSegment(value: 'jpg', label: Text('JPEG (Compact)')),
              ],
              selected: {_exportImgFormat},
              onSelectionChanged: (s) =>
                  setState(() => _exportImgFormat = s.first),
            ),
            if (_exportImgFormat == 'jpg') ...[
              const SizedBox(height: 8),
              Text('JPEG Quality: $_exportImgQuality%'),
              Slider(
                min: 40,
                max: 100,
                value: _exportImgQuality.toDouble(),
                onChanged: (v) => setState(() => _exportImgQuality = v.round()),
              ),
            ],
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _running || _targetDoc == null
                  ? null
                  : () => _runWithTiming((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('Source PDF missing.');
                      final imgs = await engine.pdfToImages(
                        bytes,
                        format: _exportImgFormat,
                        quality: _exportImgQuality,
                      );
                      final archive = Archive();
                      for (final item in imgs) {
                        archive.addFile(
                          ArchiveFile(
                            'page_${item.pageNumber}.$_exportImgFormat',
                            item.bytes.length,
                            item.bytes,
                          ),
                        );
                      }
                      final zipBytes = Uint8List.fromList(
                        ZipEncoder().encode(archive),
                      );
                      final outPath = await LocalFileStorage.resolveExportPath(
                        '${_targetDoc!.title}_pages.zip',
                      );
                      if (!kIsWeb) await File(outPath).writeAsBytes(zipBytes);
                      await ref
                          .read(libraryRepoProvider)
                          .recordOperation(
                            userId: user!.id,
                            documentId: _targetDoc!.id,
                            operationType: 'PDF_TO_IMAGES',
                            inputSummary:
                                'Rendered ${imgs.length} pages to $_exportImgFormat',
                            outputPath: outPath,
                            outputSize: zipBytes.length,
                            durationMs: sw.elapsedMilliseconds,
                          );
                      await ref.read(libraryProvider.notifier).reload();
                      try {
                        await SharePlus.instance.share(
                          ShareParams(
                            files: [
                              kIsWeb
                                  ? XFile.fromData(
                                      zipBytes,
                                      name: '${_targetDoc!.title}_pages.zip',
                                      mimeType: 'application/zip',
                                    )
                                  : XFile(outPath, mimeType: 'application/zip'),
                            ],
                          ),
                        );
                      } catch (_) {}
                      setState(
                        () => _statusMessage =
                            'Exported ${imgs.length} $_exportImgFormat images.',
                      );
                    }),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Convert Pages to Images'),
            ),
          ],
        );

      case PdfToolKind.passwordProtect:
      case PdfToolKind.permissions:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _userPwdCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Open Password (User)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _ownerPwdCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Permissions Password (Owner)',
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow Printing'),
              value: _allowPrint,
              onChanged: (v) => setState(() => _allowPrint = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow Text Copy'),
              value: _allowCopy,
              onChanged: (v) => setState(() => _allowCopy = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow Modification'),
              value: _allowModify,
              onChanged: (v) => setState(() => _allowModify = v),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: _running || _targetDoc == null
                      ? null
                      : () => _runWithTiming((sw) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) {
                            throw Exception('Source PDF missing.');
                          }
                          final protectedBytes = await engine.protectPdfOnline(
                            pdfBytes: bytes,
                            fileName: _targetDoc!.fileName,
                            userPassword: _userPwdCtrl.text,
                            ownerPassword: _ownerPwdCtrl.text,
                            allowPrint: _allowPrint,
                            allowCopy: _allowCopy,
                            allowModify: _allowModify,
                          );
                          await _saveResultToLibrary(
                            fileName: '${_targetDoc!.title}_protected.pdf',
                            bytes: protectedBytes,
                            opType: 'PROTECT_ENCRYPT',
                            summary:
                                'Encrypted ${_targetDoc!.title} (print=$_allowPrint, copy=$_allowCopy, modify=$_allowModify)',
                            durationMs: sw.elapsedMilliseconds,
                          );
                          setState(
                            () => _statusMessage =
                                '128-bit Encrypted PDF saved to library.',
                          );
                        }),
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: const Text('Protect & Encrypt PDF'),
                ),
                OutlinedButton.icon(
                  onPressed: _running || _targetDoc == null
                      ? null
                      : () => _runWithTiming((sw) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) {
                            throw Exception('Source PDF missing.');
                          }
                          final pwd = _userPwdCtrl.text.isNotEmpty
                              ? _userPwdCtrl.text
                              : _ownerPwdCtrl.text;
                          final unlockedBytes = await engine.unlockPdfOnline(
                            pdfBytes: bytes,
                            fileName: _targetDoc!.fileName,
                            password: pwd,
                          );
                          await _saveResultToLibrary(
                            fileName: '${_targetDoc!.title}_unlocked.pdf',
                            bytes: unlockedBytes,
                            opType: 'UNLOCK_PDF',
                            summary:
                                'Unlocked / decrypted ${_targetDoc!.title}',
                            durationMs: sw.elapsedMilliseconds,
                          );
                          setState(
                            () => _statusMessage =
                                'Unlocked PDF saved to library.',
                          );
                        }),
                  icon: const Icon(Icons.lock_open_rounded),
                  label: const Text('Unlock / Decrypt PDF'),
                ),
              ],
            ),
          ],
        );

      case PdfToolKind.history:
        final df = DateFormat('MMM d, y HH:mm');
        if (operations.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.receipt_long_outlined,
            title: 'No PDF operations yet',
            subtitle:
                'Every import, merge, split, compress, or export will be logged here.',
          );
        }
        return Column(
          children: operations
              .map(
                (op) => ListTile(
                  leading: const Icon(Icons.history_edu_rounded),
                  title: Text('${op.operationType} — ${op.inputSummary}'),
                  subtitle: Text(
                    '${op.status} • ${(op.outputSize / 1024).toStringAsFixed(1)} KB • ${df.format(DateTime.fromMillisecondsSinceEpoch(op.createdAt))}',
                  ),
                  trailing:
                      op.documentId != null && widget.onOpenDocument != null
                      ? IconButton(
                          tooltip: 'Open document',
                          icon: const Icon(Icons.open_in_new_rounded),
                          onPressed: () {
                            final doc = docs
                                .where((d) => d.id == op.documentId)
                                .firstOrNull;
                            if (doc != null) widget.onOpenDocument!(doc);
                          },
                        )
                      : null,
                ),
              )
              .toList(),
        );
    }
  }

  String savedPagesCount(Uint8List pdfBytes) =>
      '${(pdfBytes.length / 1024).toStringAsFixed(1)} KB';
}
