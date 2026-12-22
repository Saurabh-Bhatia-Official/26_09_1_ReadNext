import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/readnext_modules.dart';
import '../../data/database/app_database.dart';
import '../../services/activity_log_service.dart';
import '../../services/library_service.dart';
import '../../state/auth_provider.dart';
import '../../state/license_provider.dart';
import '../widgets/tools/tool_common.dart';

/// Module 50: Enterprise Tools — organisation policies, audit export & diagnostics.
class EnterpriseToolsScreen extends ConsumerStatefulWidget {
  const EnterpriseToolsScreen({super.key});

  @override
  ConsumerState<EnterpriseToolsScreen> createState() =>
      _EnterpriseToolsScreenState();
}

class _EnterpriseToolsScreenState extends ConsumerState<EnterpriseToolsScreen> {
  static const _prefKey = 'enterprise_policies_v1';
  static const List<({String id, String title, String subtitle, IconData icon})>
  _policyDefs = [
    (
      id: 'require_login',
      title: 'Require sign-in on every launch',
      subtitle: 'Do not keep a signed-in session between app restarts.',
      icon: Icons.login_rounded,
    ),
    (
      id: 'offline_only',
      title: 'Offline-only processing policy',
      subtitle: 'Team members should process documents locally without cloud services.',
      icon: Icons.cloud_off_rounded,
    ),
    (
      id: 'audit_trail',
      title: 'Maintain audit trail',
      subtitle: 'Record every tool operation locally for compliance reviews.',
      icon: Icons.fact_check_outlined,
    ),
    (
      id: 'restrict_share',
      title: 'Restrict external share bundles',
      subtitle: 'Discourage copying share summaries outside the organisation.',
      icon: Icons.share_outlined,
    ),
  ];

  Map<String, bool> _policies = {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final policies = <String, bool>{
      for (final def in _policyDefs) def.id: def.id == 'audit_trail',
    };
    try {
      final raw = await AppDatabase.instance.getPreference(_prefKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is bool) policies[key.toString()] = value;
          });
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _policies = policies;
      _loading = false;
    });
  }

  Future<void> _setPolicy(String id, bool value) async {
    setState(() => _policies = {..._policies, id: value});
    try {
      await AppDatabase.instance.setPreference(_prefKey, jsonEncode(_policies));
    } catch (_) {}
  }

  Future<void> _exportAuditLog() async {
    setState(() => _busy = true);
    try {
      final entries = await ActivityLogService.load();
      final buffer = StringBuffer()
        ..writeln('timestamp,operation,title,success,outputPath,detail');
      for (final e in entries) {
        String esc(String? s) => '"${(s ?? '').replaceAll('"', '""')}"';
        buffer.writeln(
          '${esc(e.timestamp.toIso8601String())},${esc(e.operation)},'
          '${esc(e.title)},${e.success},${esc(e.outputPath)},${esc(e.detail)}',
        );
      }
      final bytes = Uint8List.fromList(utf8.encode(buffer.toString()));
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(RegExp(r'[:T]'), '-')
          .split('.')
          .first;
      final path = await FilePicker.saveFile(
        fileName: 'ReadNext_AuditLog_$stamp.csv',
        bytes: bytes,
        mimeType: 'text/csv',
        dialogTitle: 'Save ReadNext Audit Log',
        windowsOptions: WindowsOptions(saveExtensions: ['csv']),
        darwinOptions: DarwinOptions(saveExtensions: ['csv']),
        linuxOptions: LinuxOptions(saveExtensions: ['csv']),
      );
      if (path == null) return;
      final savedPath = path.toString();
      await ActivityLogService.add(
        operation: 'Enterprise Tools',
        title: 'Audit log exported',
        detail: '${entries.length} entries',
        outputPath: savedPath.isEmpty ? null : savedPath,
      );
      if (mounted) {
        showToolSnack(context, 'Audit log exported (${entries.length} entries).');
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Audit export failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPolicies() async {
    final defaults = <String, bool>{
      for (final def in _policyDefs) def.id: def.id == 'audit_trail',
    };
    setState(() => _policies = defaults);
    try {
      await AppDatabase.instance.setPreference(_prefKey, jsonEncode(defaults));
    } catch (_) {}
    if (mounted) showToolSnack(context, 'Policies reset to defaults.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = ref.watch(authProvider);
    final license = ref.watch(licenseProvider);
    final enabledCount = _policies.values.where((v) => v).length;

    return ToolScaffold(
      title: 'Enterprise Tools',
      subtitle:
          'Organisation policies, audit log export and workspace diagnostics for teams and regulated environments.',
      icon: Icons.apartment_rounded,
      accent: const Color(0xFF334155),
      children: [
        Row(
          children: [
            Expanded(
              child: ToolStatTile(
                label: 'Modules available',
                value: '${ReadNextCatalog.all.length}',
                icon: Icons.grid_view_rounded,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ToolStatTile(
                label: 'Active policies',
                value: '$enabledCount / ${_policyDefs.length}',
                icon: Icons.policy_outlined,
                color: const Color(0xFF4F46E5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ToolSectionCard(
          title: 'Workspace diagnostics',
          icon: Icons.monitor_heart_outlined,
          child: Column(
            children: [
              _diagRow('Application', '${AppConstants.appName} v${AppConstants.appVersion}'),
              _diagRow('License plan', license.isPremium ? license.planLabel : 'Free'),
              _diagRow('Signed-in user', result.user?.displayName ?? 'Guest'),
              _diagRow('Workspace mode', 'Local-first · offline capable'),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Organisation policies',
          icon: Icons.policy_outlined,
          trailing: TextButton(
            onPressed: _loading ? null : _resetPolicies,
            child: const Text('Reset'),
          ),
          child: _loading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  children: [
                    for (final def in _policyDefs)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        secondary: Icon(
                          def.icon,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(
                          def.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          def.subtitle,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        value: _policies[def.id] ?? false,
                        onChanged: (v) => _setPolicy(def.id, v),
                      ),
                  ],
                ),
        ),
        ToolSectionCard(
          title: 'Audit & compliance',
          icon: Icons.receipt_long_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ToolInfoBanner(
                text:
                    'Export your full activity history as a CSV audit log with timestamps, operations, results and output paths. Perfect for team compliance reviews.',
                icon: Icons.info_outline_rounded,
                color: Color(0xFF334155),
              ),
              const SizedBox(height: 4),
              ToolPrimaryButton(
                icon: Icons.download_rounded,
                color: const Color(0xFF334155),
                label: 'Export Audit Log (CSV)',
                busy: _busy,
                onPressed: _exportAuditLog,
              ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Bulk workspace tools',
          icon: Icons.inventory_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.folder_copy_outlined, size: 16),
                    label: const Text('Library folders & items'),
                    onPressed: () async {
                      final folders = await LibraryService.loadFolders();
                      final items = await LibraryService.loadItems();
                      if (context.mounted) {
                        showToolSnack(
                          context,
                          'Workspace holds ${items.length} item(s) in ${folders.length} folder(s).',
                        );
                      }
                    },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.history_rounded, size: 16),
                    label: const Text('Count audit entries'),
                    onPressed: () async {
                      final entries = await ActivityLogService.load();
                      if (context.mounted) {
                        showToolSnack(
                          context,
                          '${entries.length} audit entr${entries.length == 1 ? 'y' : 'ies'} recorded.',
                        );
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _diagRow(String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
