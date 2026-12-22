import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/activity_log_service.dart';
import '../../../services/file_service.dart';
import '../../../services/pdf/pdf_organizer_service.dart';
import '../../../state/queue_provider.dart';
import 'tool_common.dart';

class _MergeEntry {
  final PickedPdfFile file;
  final int pageCount;

  /// Empty string means "include every page of this document".
  final String pageSpec;

  const _MergeEntry({
    required this.file,
    required this.pageCount,
    this.pageSpec = '',
  });

  _MergeEntry copyWith({String? pageSpec}) => _MergeEntry(
    file: file,
    pageCount: pageCount,
    pageSpec: pageSpec ?? this.pageSpec,
  );

  bool get usesAllPages => pageSpec.trim().isEmpty;

  List<int>? get selectedPages {
    if (usesAllPages) return null;
    if (pageCount <= 0) return const [];
    return PdfOrganizerService.parsePageList(pageSpec, pageCount);
  }

  bool get hasValidSelection =>
      usesAllPages || (pageCount > 0 && (selectedPages?.isNotEmpty ?? false));

  int get selectedPageCount {
    if (usesAllPages) return pageCount;
    return selectedPages?.length ?? 0;
  }

  String get pagesLabel {
    if (usesAllPages) {
      return pageCount > 0 ? 'All pages ($pageCount)' : 'All pages';
    }
    final pages = selectedPages ?? const <int>[];
    if (pages.isEmpty) return 'Invalid page selection';
    final preview = pages.take(6).join(', ');
    final suffix = pages.length > 6 ? '…' : '';
    return '${pages.length} page${pages.length == 1 ? '' : 's'}: $preview$suffix';
  }
}

class MergeToolView extends ConsumerStatefulWidget {
  const MergeToolView({super.key});

  @override
  ConsumerState<MergeToolView> createState() => _MergeToolViewState();
}

class _MergeToolViewState extends ConsumerState<MergeToolView> {
  final List<_MergeEntry> _entries = [];
  bool _isProcessing = false;
  double _progress = 0.0;
  String? _statusMessage;
  Uint8List? _resultBytes;
  int _resultPages = 0;
  String? _savedPath;

  int get _totalSelectedPages =>
      _entries.fold(0, (sum, entry) => sum + entry.selectedPageCount);

  bool get _canMerge =>
      _entries.length >= 2 &&
      !_isProcessing &&
      _entries.every((entry) => entry.hasValidSelection) &&
      _totalSelectedPages > 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ToolScaffold(
      title: 'Merge PDF',
      subtitle:
          'Combine multiple PDFs into one file. Drag the handle (or use the arrows) to set the order, and optionally pick specific pages from each document.',
      icon: Icons.call_merge_rounded,
      accent: const Color(0xFF1E88E5),
      children: [
        Row(
          children: [
            FilledButton.icon(
              onPressed: _isProcessing ? null : _pickFiles,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add PDF Documents'),
            ),
            const SizedBox(width: 10),
            if (_entries.isNotEmpty)
              OutlinedButton.icon(
                onPressed: _isProcessing
                    ? null
                    : () => setState(() {
                        _entries.clear();
                        _resultBytes = null;
                        _savedPath = null;
                      }),
                icon: const Icon(Icons.clear_all_rounded),
                label: const Text('Clear All'),
              ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_entries.length} file${_entries.length == 1 ? '' : 's'} · '
                '${_totalSelectedPages > 0 ? '$_totalSelectedPages output pages' : 'no pages yet'}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_entries.isEmpty)
          ToolSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 26),
            child: ToolEmptyState(
              icon: Icons.call_merge_rounded,
              title: 'No PDF files added yet',
              message:
                  'Add two or more PDF documents to combine them. The order in this list is the order in the merged output.',
              action: FilledButton.tonalIcon(
                onPressed: _isProcessing ? null : _pickFiles,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Choose PDF files'),
              ),
            ),
          )
        else
          ToolSectionCard(
            title: 'Merge order',
            icon: Icons.reorder_rounded,
            trailing: Text(
              'Drag ⠿ to reorder',
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: _entries.length,
              onReorderItem: (oldIndex, newIndex) {
                setState(() {
                  final item = _entries.removeAt(oldIndex);
                  final target = newIndex.clamp(0, _entries.length);
                  _entries.insert(target, item);
                });
              },
              itemBuilder: (context, index) {
                final entry = _entries[index];
                final file = entry.file;
                final sizeKb = (file.bytes.length / 1024).toStringAsFixed(1);
                final selectionValid = entry.hasValidSelection;
                return Padding(
                  key: ObjectKey(entry),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selectionValid
                            ? theme.dividerColor.withValues(alpha: 0.6)
                            : Colors.red.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: const Color(
                            0xFF1E88E5,
                          ).withValues(alpha: 0.15),
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E88E5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$sizeKb KB${file.path == null ? '' : ' · ${file.path}'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: _isProcessing ? null : () => _editPages(index),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (selectionValid
                                          ? const Color(0xFF1E88E5)
                                          : Colors.red)
                                      .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    (selectionValid
                                            ? const Color(0xFF1E88E5)
                                            : Colors.red)
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 14,
                                  color: selectionValid
                                      ? const Color(0xFF1E88E5)
                                      : Colors.red,
                                ),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 170,
                                  ),
                                  child: Text(
                                    entry.pagesLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: selectionValid
                                          ? const Color(0xFF1E88E5)
                                          : Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                          ),
                          tooltip: 'Move Up',
                          onPressed: index > 0 && !_isProcessing
                              ? () => setState(() {
                                  final item = _entries.removeAt(index);
                                  _entries.insert(index - 1, item);
                                })
                              : null,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                          ),
                          tooltip: 'Move Down',
                          onPressed:
                              index < _entries.length - 1 && !_isProcessing
                              ? () => setState(() {
                                  final item = _entries.removeAt(index);
                                  _entries.insert(index + 1, item);
                                })
                              : null,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.red,
                            size: 20,
                          ),
                          tooltip: 'Remove',
                          onPressed: _isProcessing
                              ? null
                              : () => setState(() => _entries.removeAt(index)),
                        ),
                        ReorderableDragStartListener(
                          index: index,
                          enabled: !_isProcessing,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

        if (_isProcessing) ...[
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              minHeight: 7,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _statusMessage ?? 'Merging documents…',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
        ],

        if (_entries.isNotEmpty && !_entries.every((e) => e.hasValidSelection))
          const ToolInfoBanner(
            text:
                'One or more files have an invalid page selection. Tap the page chip on the file to fix it.',
            icon: Icons.warning_amber_rounded,
            color: Colors.red,
          ),

        ToolPrimaryButton(
          icon: Icons.merge_type_rounded,
          label: _entries.length < 2
              ? 'Add at least 2 PDFs to merge'
              : 'Merge ${_entries.length} PDFs into One',
          busy: _isProcessing,
          onPressed: _canMerge ? _handleMerge : null,
        ),

        if (_resultBytes != null) ...[
          const SizedBox(height: 16),
          _MergeResultCard(
            bytes: _resultBytes!,
            pageCount: _resultPages,
            savedPath: _savedPath,
            onSave: _saveResult,
            onOpen: _openResult,
          ),
        ],
      ],
    );
  }

  Future<void> _pickFiles() async {
    try {
      final files = await FileService.pickMultiplePdfFilesWithData();
      if (!mounted || files.isEmpty) return;
      setState(() {
        for (final file in files) {
          final key = '${file.path ?? ''}|${file.name}|${file.bytes.length}';
          final alreadyAdded = _entries.any(
            (e) =>
                '${e.file.path ?? ''}|${e.file.name}|${e.file.bytes.length}' ==
                key,
          );
          if (!alreadyAdded) {
            _entries.add(
              _MergeEntry(file: file, pageCount: readPdfPageCount(file.bytes)),
            );
          }
        }
        _resultBytes = null;
        _savedPath = null;
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(
          context,
          'Could not read selected PDFs: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _editPages(int index) async {
    final entry = _entries[index];
    final controller = TextEditingController(text: entry.pageSpec);
    final hasKnownCount = entry.pageCount > 0;

    final result = await showDialog<_MergeEntry?>(
      context: context,
      builder: (dialogContext) {
        String? errorText;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void apply(String spec) {
              final clean = spec.trim();
              if (clean.isNotEmpty) {
                if (!hasKnownCount) {
                  setDialogState(
                    () => errorText =
                        'Could not detect the page count of this PDF. Keep it as "All pages".',
                  );
                  return;
                }
                final pages = PdfOrganizerService.parsePageList(
                  clean,
                  entry.pageCount,
                );
                if (pages.isEmpty) {
                  setDialogState(
                    () => errorText =
                        'Enter pages between 1 and ${entry.pageCount}, e.g. 1-3, 5',
                  );
                  return;
                }
              }
              Navigator.of(dialogContext).pop(entry.copyWith(pageSpec: clean));
            }

            return AlertDialog(
              title: Text(
                'Pages to include',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      entry.file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasKnownCount
                          ? 'Document has ${entry.pageCount} page(s). Leave empty to include every page.'
                          : 'Page count could not be detected for this document.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Page selection',
                        hintText: hasKnownCount
                            ? 'e.g. 1-3, 5 (empty = all pages)'
                            : 'Empty = all pages',
                        errorText: errorText,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: apply,
                    ),
                    if (hasKnownCount) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ActionChip(
                            label: const Text('All pages'),
                            onPressed: () => apply(''),
                          ),
                          ActionChip(
                            label: Text('First ${entry.pageCount.clamp(1, 1)}'),
                            onPressed: () => apply('1'),
                          ),
                          if (entry.pageCount >= 2)
                            ActionChip(
                              label: Text(
                                'Last ${(entry.pageCount - 1).clamp(1, entry.pageCount)}–${entry.pageCount}',
                              ),
                              onPressed: () => apply(
                                '${entry.pageCount - 1}-${entry.pageCount}',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => apply(controller.text),
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    if (result != null && mounted) {
      setState(() {
        _entries[index] = result;
        _resultBytes = null;
      });
    }
  }

  Future<void> _handleMerge() async {
    if (!_canMerge) return;
    setState(() {
      _isProcessing = true;
      _progress = 0.05;
      _statusMessage = 'Rendering pages…';
      _resultBytes = null;
      _savedPath = null;
    });

    final queue = ref.read(queueProvider.notifier);
    final taskId = queue.enqueueTask(
      title: 'Merge ${_entries.length} PDFs',
      operationName: 'Merge',
    );
    queue.startProcessing(taskId);

    try {
      final mergedBytes = await PdfOrganizerService.mergePdfs(
        pdfByteList: _entries.map((entry) => entry.file.bytes).toList(),
        pageSelections: _entries.map((entry) => entry.selectedPages).toList(),
        onProgress: (p) {
          if (mounted) {
            setState(() {
              _progress = p.clamp(0.0, 1.0);
              _statusMessage = 'Merging pages: ${(p * 100).toInt()}%';
            });
          }
          queue.updateProgress(taskId, p.clamp(0.0, 1.0));
        },
      );

      final outputPages = readPdfPageCount(mergedBytes);
      if (outputPages == 0) {
        throw StateError('The merged document could not be verified.');
      }

      if (!mounted) return;
      setState(() {
        _resultBytes = mergedBytes;
        _resultPages = outputPages;
      });

      final savePath = await _saveResult(recordActivity: false);
      if (savePath != null) {
        queue.completeTask(
          taskId,
          outputPath: savePath,
          successMessage: 'PDFs merged successfully.',
        );
        await ActivityLogService.add(
          operation: 'Merge PDF',
          title: 'Merged ${_entries.length} PDFs',
          detail:
              '$outputPages pages · ${_entries.map((e) => e.file.name).join(', ')}',
          outputPath: savePath,
        );
      } else {
        queue.completeTask(
          taskId,
          outputPath: '',
          successMessage: 'Merge ready — save the file to keep it.',
        );
      }
    } catch (e) {
      queue.failTask(taskId, error: e.toString());
      if (mounted) {
        showToolSnack(context, 'Merge failed: $e', isError: true);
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

  Future<String?> _saveResult({bool recordActivity = true}) async {
    final bytes = _resultBytes;
    if (bytes == null) return null;
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final path = await FileService.savePdfFile(
      fileName: 'Merged_$stamp.pdf',
      bytes: bytes,
      dialogTitle: 'Save Merged PDF',
    );
    if (path == null) return null;
    if (recordActivity) {
      await ActivityLogService.add(
        operation: 'Merge PDF',
        title: 'Merged PDF',
        detail: '$_resultPages pages',
        outputPath: path,
      );
    }
    if (mounted) {
      setState(() => _savedPath = path);
      showToolSnack(
        context,
        'Merged PDF saved · ${FileService.getFileName(path)}',
        action: SnackBarAction(label: 'Open', onPressed: _openResult),
      );
    }
    return path;
  }

  void _openResult() {
    final saved = _savedPath;
    if (!kIsWeb && saved != null) {
      openPdfInViewer(
        context,
        ref,
        path: saved,
        bytes: _resultBytes,
        name: 'Merged.pdf',
      );
    } else if (_resultBytes != null) {
      openPdfInViewer(context, ref, bytes: _resultBytes, name: 'Merged.pdf');
    }
  }
}

class _MergeResultCard extends StatelessWidget {
  final Uint8List bytes;
  final int pageCount;
  final String? savedPath;
  final Future<String?> Function() onSave;
  final VoidCallback onOpen;

  const _MergeResultCard({
    required this.bytes,
    required this.pageCount,
    required this.savedPath,
    required this.onSave,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sizeKb = (bytes.length / 1024).toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: Color(0xFF10B981),
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  savedPath == null
                      ? 'Merged PDF is ready (not saved yet)'
                      : 'Merged PDF saved successfully',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$pageCount pages · $sizeKb KB${savedPath == null ? '' : '\n${savedPath!}'}',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('Open in Viewer'),
              ),
              if (savedPath == null)
                OutlinedButton.icon(
                  onPressed: () => onSave(),
                  icon: const Icon(Icons.save_alt_rounded, size: 18),
                  label: const Text('Save As…'),
                ),
              if (savedPath != null)
                OutlinedButton.icon(
                  onPressed: () => FileService.openFileOrFolder(savedPath!),
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: const Text('Show in Folder'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
