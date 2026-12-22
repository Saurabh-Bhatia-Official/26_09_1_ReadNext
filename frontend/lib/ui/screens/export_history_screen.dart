import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/activity_log_service.dart';
import '../../services/file_service.dart';
import '../widgets/tools/tool_common.dart';

/// Module 35: PDF Export & History — every export/conversion with quick access.
class ExportHistoryScreen extends ConsumerStatefulWidget {
  const ExportHistoryScreen({super.key});

  @override
  ConsumerState<ExportHistoryScreen> createState() =>
      _ExportHistoryScreenState();
}

class _ExportHistoryScreenState extends ConsumerState<ExportHistoryScreen> {
  List<ActivityEntry> _entries = const [];
  bool _loading = true;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final entries = await ActivityLogService.load();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  List<ActivityEntry> get _filtered {
    switch (_filter) {
      case 'Exports':
        return _entries.where((e) => e.hasOutput).toList();
      case 'Failed':
        return _entries.where((e) => !e.success).toList();
      default:
        return _entries;
    }
  }

  Future<void> _clear() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear activity history?'),
        content: const Text(
          'This removes the history list only. Saved files on your device are not deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear History'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ActivityLogService.clear();
    await _reload();
    if (mounted) showToolSnack(context, 'Export history cleared.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filtered;
    final exports = _entries.where((e) => e.hasOutput).length;
    final failed = _entries.where((e) => !e.success).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF Export & History'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (_entries.isNotEmpty)
            IconButton(
              tooltip: 'Clear history',
              onPressed: _clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Row(
              children: [
                Expanded(
                  child: ToolStatTile(
                    label: 'Operations logged',
                    value: '${_entries.length}',
                    icon: Icons.history_rounded,
                    color: const Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ToolStatTile(
                    label: 'Saved exports',
                    value: '$exports',
                    icon: Icons.save_alt_rounded,
                    color: const Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ToolStatTile(
                    label: 'Failed',
                    value: '$failed',
                    icon: Icons.error_outline_rounded,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                for (final f in const ['All', 'Exports', 'Failed'])
                  ChoiceChip(
                    label: Text(f),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: ToolEmptyState(
                  icon: Icons.history_toggle_off_rounded,
                  title: _entries.isEmpty
                      ? 'No operations yet'
                      : 'Nothing matches this filter',
                  message: _entries.isEmpty
                      ? 'Merge, split, compress, convert or export a PDF and it will appear here with a shortcut to open the saved file.'
                      : 'Try a different filter to see your earlier ReadNext activity.',
                  action: FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.grid_view_rounded),
                    label: const Text('Browse Tools'),
                  ),
                ),
              )
            else
              for (final entry in filtered)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.dividerColor.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: (entry.success
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFDC2626))
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              entry.success
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.error_outline_rounded,
                              size: 19,
                              color: entry.success
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFDC2626),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.operation,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  entry.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            entry.formattedTime,
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (entry.detail != null &&
                          entry.detail!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          entry.detail!,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ],
                      if (entry.hasOutput) ...[
                        const SizedBox(height: 8),
                        Text(
                          entry.outputPath!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () {
                                final path = entry.outputPath!;
                                if (path.toLowerCase().endsWith('.pdf')) {
                                  openPdfInViewer(context, ref, path: path);
                                } else {
                                  FileService.openFileOrFolder(path);
                                }
                              },
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 16,
                              ),
                              label: const Text('Open'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () =>
                                  FileService.openFileOrFolder(entry.outputPath!),
                              icon: const Icon(
                                Icons.folder_open_rounded,
                                size: 16,
                              ),
                              label: const Text('Show in Folder'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: entry.outputPath!),
                                );
                                showToolSnack(context, 'Output path copied.');
                              },
                              icon: const Icon(Icons.copy_rounded, size: 15),
                              label: const Text('Copy Path'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
