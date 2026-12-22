import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/attachment_service.dart';
import '../../services/file_service.dart';
import '../../state/library_provider.dart';
import '../widgets/tools/tool_common.dart';

/// Module 33: File Attachments & Share — attach supporting files to documents.
class AttachmentsShareScreen extends ConsumerStatefulWidget {
  const AttachmentsShareScreen({super.key});

  @override
  ConsumerState<AttachmentsShareScreen> createState() =>
      _AttachmentsShareScreenState();
}

class _AttachmentsShareScreenState
    extends ConsumerState<AttachmentsShareScreen> {
  static const _generalKey = '__general__';
  String _documentKey = _generalKey;
  List<AttachmentRecord> _attachments = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final list = await AttachmentService.loadFor(_documentKey);
    if (!mounted) return;
    setState(() {
      _attachments = list;
      _loading = false;
    });
  }

  Future<void> _addFiles() async {
    setState(() => _busy = true);
    try {
      final picked = await FileService.pickAnyFilesWithData();
      if (picked.isEmpty) return;
      await AttachmentService.addPickedFiles(
        _documentKey,
        [
          for (final f in picked)
            (
              name: f.name,
              path: f.path ?? f.name,
              sizeBytes: f.bytes.length,
            ),
        ],
      );
      await _reload();
      if (mounted) {
        showToolSnack(
          context,
          'Attached ${picked.length} file${picked.length == 1 ? '' : 's'}.',
        );
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not attach files: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(AttachmentRecord record) async {
    await AttachmentService.remove(_documentKey, record.path);
    await _reload();
    if (mounted) showToolSnack(context, 'Removed "${record.name}".');
  }

  void _copyShareSummary(String documentLabel, String? documentPath) {
    final buffer = StringBuffer()
      ..writeln('ReadNext share bundle · $documentLabel');
    if (documentPath != null && documentPath.isNotEmpty) {
      buffer.writeln('Document: $documentPath');
    }
    if (_attachments.isNotEmpty) {
      buffer.writeln('Attachments (${_attachments.length}):');
      for (final a in _attachments) {
        buffer.writeln('• ${a.name} (${a.sizeLabel}) — ${a.path}');
      }
    } else {
      buffer.writeln('No attachments.');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    showToolSnack(
      context,
      'Share summary copied — paste it into any chat or email.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final library = ref.watch(libraryProvider);
    final items = library.activeItems;
    final selectedItem = _documentKey == _generalKey
        ? null
        : items.where((i) => (i.path ?? i.id) == _documentKey).firstOrNull;
    final documentLabel = _documentKey == _generalKey
        ? 'General files'
        : selectedItem?.title ?? 'Document';
    final documentPath = selectedItem?.path;

    return ToolScaffold(
      title: 'File Attachments & Share',
      subtitle:
          'Attach invoices, images or notes to any library document, then copy a share-ready bundle in one tap.',
      icon: Icons.attach_file_rounded,
      accent: const Color(0xFF0891B2),
      children: [
        ToolSectionCard(
          title: 'Choose a document',
          icon: Icons.picture_as_pdf_outlined,
          trailing: IconButton(
            tooltip: 'Refresh attachments',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
          child: DropdownButtonFormField<String>(
            initialValue: _documentKey,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Attach files to',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.folder_open_rounded),
            ),
            items: [
              const DropdownMenuItem(
                value: _generalKey,
                child: Text('General attachments (not tied to a document)'),
              ),
              for (final item in items)
                DropdownMenuItem(
                  value: item.path ?? item.id,
                  child: Text(
                    item.title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) async {
                    if (value == null) return;
                    setState(() => _documentKey = value);
                    await _reload();
                  },
          ),
        ),
        ToolSectionCard(
          title: 'Attachments (${_attachments.length})',
          icon: Icons.attach_file_rounded,
          trailing: TextButton.icon(
            onPressed: _busy ? null : _addFiles,
            icon: _busy
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add files'),
          ),
          child: _loading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _attachments.isEmpty
              ? ToolEmptyState(
                  icon: Icons.attach_file_rounded,
                  title: 'No files attached to $documentLabel',
                  message:
                      'Attach supporting files such as spreadsheets, images, receipts or source notes. References are stored locally on this device.',
                  action: FilledButton.tonalIcon(
                    onPressed: _busy ? null : _addFiles,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Attach files'),
                  ),
                )
              : Column(
                  children: [
                    for (final record in _attachments)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.dividerColor.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF0891B2,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                _iconForName(record.name),
                                size: 19,
                                color: const Color(0xFF0891B2),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    record.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${record.sizeLabel} · ${record.path}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!kIsWeb)
                              IconButton(
                                tooltip: 'Open attachment',
                                onPressed: () {
                                  if (File(record.path).existsSync()) {
                                    FileService.openFileOrFolder(record.path);
                                  } else {
                                    showToolSnack(
                                      context,
                                      'File no longer exists at this path.',
                                      isError: true,
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 18,
                                ),
                              ),
                            IconButton(
                              tooltip: 'Remove attachment',
                              onPressed: () => _remove(record),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        ToolSectionCard(
          title: 'Share',
          icon: Icons.share_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Document: $documentLabel${documentPath == null ? '' : '\n$documentPath'}',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final files = <XFile>[
                        if (!kIsWeb &&
                            documentPath != null &&
                            File(documentPath).existsSync())
                          XFile(documentPath),
                        for (final a in _attachments)
                          if (!kIsWeb && File(a.path).existsSync()) XFile(a.path),
                      ];
                      if (files.isNotEmpty) {
                        await SharePlus.instance.share(
                          ShareParams(
                            files: files,
                            text: 'Shared from ReadNext: $documentLabel',
                          ),
                        );
                      } else {
                        await SharePlus.instance.share(
                          ShareParams(
                            text:
                                'ReadNext Share Bundle · $documentLabel\n'
                                '${_attachments.map((a) => '• ${a.name} (${a.sizeLabel})').join('\n')}',
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share (Email / App)'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _copyShareSummary(documentLabel, documentPath),
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Copy Share Bundle'),
                  ),
                  if (!kIsWeb &&
                      documentPath != null &&
                      File(documentPath).existsSync())
                    OutlinedButton.icon(
                      onPressed: () => FileService.openFileOrFolder(documentPath),
                      icon: const Icon(Icons.folder_open_rounded, size: 18),
                      label: const Text('Show Document in Folder'),
                    ),
                  if (!kIsWeb && _attachments.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => FileService.openFileOrFolder(
                        _attachments.first.path,
                      ),
                      icon: const Icon(Icons.attach_file_rounded, size: 18),
                      label: const Text('Show First Attachment'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Tip: The share bundle is a plain-text list of document and attachment paths you can paste into email, chat or a ticket.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  IconData _iconForName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) return Icons.picture_as_pdf_outlined;
    if (lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp')) {
      return Icons.image_outlined;
    }
    if (lower.endsWith('.xlsx') || lower.endsWith('.csv')) {
      return Icons.table_chart_outlined;
    }
    if (lower.endsWith('.docx') || lower.endsWith('.txt')) {
      return Icons.description_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }
}
