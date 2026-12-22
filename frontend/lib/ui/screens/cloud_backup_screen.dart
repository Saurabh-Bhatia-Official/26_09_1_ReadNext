import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../data/database/app_database.dart';
import '../../services/activity_log_service.dart';
import '../../state/library_provider.dart';
import '../widgets/tools/tool_common.dart';

/// Module 46: Unlimited Workspace & Cloud Backup (portable workspace backup file).
class CloudBackupScreen extends ConsumerStatefulWidget {
  const CloudBackupScreen({super.key});

  @override
  ConsumerState<CloudBackupScreen> createState() => _CloudBackupScreenState();
}

class _CloudBackupScreenState extends ConsumerState<CloudBackupScreen> {
  static const _lastExportKey = 'backup_last_export_v1';
  static const _lastRestoreKey = 'backup_last_restore_v1';

  /// Workspace preferences included in a backup file.
  static const List<String> _backupKeys = [
    'themeMode',
    'accent',
    'textScale',
    'isLeftPanelOpen',
    'library_folders_v1',
    'library_items_v1',
    'library_seeded_v1',
    'activity_history_v1',
    'attachments_v1',
    'collaboration_comments_v1',
    'enterprise_policies_v1',
    'reading_prefs_v1',
    'auth_users_v1',
  ];

  bool _busy = false;
  String? _lastExport;
  String? _lastRestore;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final lastExport = await AppDatabase.instance.getPreference(_lastExportKey);
      final lastRestore = await AppDatabase.instance.getPreference(_lastRestoreKey);
      if (!mounted) return;
      setState(() {
        _lastExport = lastExport;
        _lastRestore = lastRestore;
      });
    } catch (_) {}
  }

  String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}';
  }

  Future<void> _exportBackup() async {
    setState(() => _busy = true);
    try {
      final entries = <String, String>{};
      for (final key in _backupKeys) {
        try {
          final value = await AppDatabase.instance.getPreference(key);
          if (value != null) entries[key] = value;
        } catch (_) {}
      }
      final now = DateTime.now();
      final payload = {
        'app': AppConstants.appName,
        'format': 'readnext-backup-v1',
        'version': AppConstants.appVersion,
        'exportedAt': now.toIso8601String(),
        'entries': entries,
      };
      final bytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(payload)),
      );
      final fileName = 'ReadNext_Backup_${_stamp()}.json';
      final path = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: 'Save ReadNext Workspace Backup',
        windowsOptions: WindowsOptions(saveExtensions: ['json']),
        darwinOptions: DarwinOptions(saveExtensions: ['json']),
        linuxOptions: LinuxOptions(saveExtensions: ['json']),
      );
      if (path == null) return;
      final savedPath = path.toString();
      final savedAt = now.toIso8601String();
      try {
        await AppDatabase.instance.setPreference(_lastExportKey, savedAt);
      } catch (_) {}
      await ActivityLogService.add(
        operation: 'Cloud Backup',
        title: 'Workspace backup exported',
        detail: '${entries.length} data set(s) · ${(bytes.length / 1024).toStringAsFixed(1)} KB',
        outputPath: savedPath.isEmpty ? null : savedPath,
      );
      if (mounted) {
        setState(() => _lastExport = savedAt);
        showToolSnack(
          context,
          'Backup saved (${entries.length} data sets, ${(bytes.length / 1024).toStringAsFixed(1)} KB).',
        );
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Backup failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
        dialogTitle: 'Choose a ReadNext Backup (.json)',
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const FormatException('The backup file is empty.');
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map || decoded['format'] != 'readnext-backup-v1') {
        throw const FormatException(
          'This is not a ReadNext backup file (expected format readnext-backup-v1).',
        );
      }
      final entriesRaw = decoded['entries'];
      if (entriesRaw is! Map) {
        throw const FormatException('The backup file has no workspace entries.');
      }
      int restored = 0;
      entriesRaw.forEach((key, value) {
        if (key is String && value is String) {
          // Applied below sequentially; collect first.
        }
      });
      for (final entry in entriesRaw.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && value is String) {
          try {
            await AppDatabase.instance.setPreference(key, value);
            restored++;
          } catch (_) {}
        }
      }
      final restoredAt = DateTime.now().toIso8601String();
      try {
        await AppDatabase.instance.setPreference(_lastRestoreKey, restoredAt);
      } catch (_) {}
      try {
        await ref.read(libraryProvider.notifier).load();
      } catch (_) {}
      await ActivityLogService.add(
        operation: 'Cloud Backup',
        title: 'Workspace backup restored',
        detail: '$restored data set(s) restored from ${file.name}',
        outputPath: file.path,
      );
      if (mounted) {
        setState(() => _lastRestore = restoredAt);
        showToolSnack(context, 'Restored $restored data set(s) from backup.');
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Restore failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatStamp(String? iso) {
    if (iso == null || iso.isEmpty) return 'Never';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final local = parsed.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}-${two(local.month)}-${local.year} ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final library = ref.watch(libraryProvider);
    return ToolScaffold(
      title: 'Unlimited Workspace & Cloud Backup',
      subtitle:
          'Export your entire workspace — library, folders, history, attachments and preferences — into one portable backup file and restore it anytime, on any device.',
      icon: Icons.cloud_upload_outlined,
      accent: const Color(0xFF0284C7),
      children: [
        Row(
          children: [
            Expanded(
              child: ToolStatTile(
                label: 'Library documents',
                value: '${library.items.length}',
                icon: Icons.picture_as_pdf_outlined,
                color: const Color(0xFF2563EB),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ToolStatTile(
                label: 'Folders & tags',
                value:
                    '${library.folders.length} / ${library.allTags.length}',
                icon: Icons.folder_special_outlined,
                color: const Color(0xFFF59E0B),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ToolStatTile(
                label: 'Backup data sets',
                value: '${_backupKeys.length}',
                icon: Icons.inventory_2_outlined,
                color: const Color(0xFF0284C7),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ToolSectionCard(
          title: 'Backup status',
          icon: Icons.schedule_rounded,
          child: Column(
            children: [
              _infoRow(
                Icons.cloud_done_outlined,
                'Last backup exported',
                _formatStamp(_lastExport),
                theme,
              ),
              const Divider(height: 20),
              _infoRow(
                Icons.settings_backup_restore_rounded,
                'Last backup restored',
                _formatStamp(_lastRestore),
                theme,
              ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Create a backup',
          icon: Icons.backup_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ToolInfoBanner(
                text:
                    'The backup is a single JSON file containing your library index, folders, tags, trash state, export history, attachments list, collaboration comments, policies and appearance preferences. PDF files themselves are referenced by path and are not duplicated.',
                icon: Icons.info_outline_rounded,
                color: Color(0xFF0284C7),
              ),
              const SizedBox(height: 4),
              ToolPrimaryButton(
                icon: Icons.cloud_upload_outlined,
                color: const Color(0xFF0284C7),
                label: 'Export Workspace Backup (.json)',
                busy: _busy,
                onPressed: _exportBackup,
              ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Restore a backup',
          icon: Icons.settings_backup_restore_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ToolInfoBanner(
                text:
                    'Restoring replaces matching workspace data sets with the backup contents. Your current files on disk are never deleted.',
                icon: Icons.warning_amber_rounded,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _busy ? null : _restoreBackup,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text(
                  'Choose Backup File & Restore',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, String value, ThemeData theme) {
    return Row(
      children: [
        Icon(icon, size: 19, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}
