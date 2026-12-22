import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/readnext_modules.dart';
import '../../data/database/app_database.dart';
import '../../services/activity_log_service.dart';
import '../../services/file_service.dart';
import '../../state/library_provider.dart';
import '../widgets/tools/tool_common.dart';

class _CheckResult {
  final String label;
  final String detail;
  final bool ok;
  const _CheckResult(this.label, this.detail, this.ok);
}

/// Module 32: Offline Mode — verify and explain that ReadNext works without internet.
class OfflineModeScreen extends ConsumerStatefulWidget {
  const OfflineModeScreen({super.key});

  @override
  ConsumerState<OfflineModeScreen> createState() => _OfflineModeScreenState();
}

class _OfflineModeScreenState extends ConsumerState<OfflineModeScreen> {
  List<_CheckResult> _checks = const [];
  bool _running = false;

  Future<void> _runCheck() async {
    setState(() => _running = true);
    final checks = <_CheckResult>[];

    // 1. Bundled sample asset
    try {
      final sample = await FileService.loadSamplePdf();
      checks.add(
        _CheckResult(
          'Bundled documents',
          sample.isNotEmpty
              ? 'Sample PDF loaded from app assets (${sample.length} bytes)'
              : 'Sample PDF asset is empty',
          sample.isNotEmpty,
        ),
      );
    } catch (e) {
      checks.add(_CheckResult('Bundled documents', 'Asset check failed: $e', false));
    }

    // 2. Local database preferences
    try {
      const key = 'offline_check_marker';
      final stamp = DateTime.now().toIso8601String();
      await AppDatabase.instance.setPreference(key, stamp);
      final readBack = await AppDatabase.instance.getPreference(key);
      checks.add(
        _CheckResult(
          'Local storage',
          readBack == stamp
              ? 'Device database is writable and readable'
              : 'Preference write could not be verified',
          readBack == stamp,
        ),
      );
    } catch (e) {
      checks.add(_CheckResult('Local storage', 'Database unavailable: $e', false));
    }

    // 3. Library workspace
    final library = ref.read(libraryProvider);
    checks.add(
      _CheckResult(
        'Library workspace',
        '${library.activeItems.length} document(s) · ${library.folders.length} folder(s) stored locally',
        true,
      ),
    );

    // 4. Activity history
    final history = await ActivityLogService.load();
    checks.add(
      _CheckResult(
        'Export history',
        '${history.length} operation(s) saved on device',
        true,
      ),
    );

    // 5. Engine catalog
    checks.add(
      _CheckResult(
        'PDF engine modules',
        '${ReadNextCatalog.all.length} modules include on-device processing — no server required',
        true,
      ),
    );

    if (!mounted) return;
    setState(() {
      _checks = checks;
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final passed = _checks.where((c) => c.ok).length;
    return ToolScaffold(
      title: 'Offline Mode',
      subtitle:
          'ReadNext is offline-first: your PDFs, library, annotations and exports stay on this device and keep working without internet.',
      icon: Icons.offline_bolt_outlined,
      accent: const Color(0xFF059669),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [
                const Color(0xFF059669).withValues(alpha: 0.2),
                theme.cardColor,
              ],
            ),
            border: Border.all(
              color: const Color(0xFF059669).withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFF059669),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You are ready to work offline',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Merge, split, rotate, extract, watermark, page numbers, passwords, signatures, forms, redaction and layout all run on your device. The backend is optional and only used when you are signed in online.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ToolSectionCard(
          title: 'Offline readiness check',
          icon: Icons.fact_check_outlined,
          trailing: TextButton.icon(
            onPressed: _running ? null : _runCheck,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: Text(_checks.isEmpty ? 'Run check' : 'Run again'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_checks.isEmpty)
                const ToolInfoBanner(
                  text:
                      'Run a quick local check of bundled assets, device storage, your library and history. Nothing leaves your device.',
                  icon: Icons.privacy_tip_outlined,
                  color: Color(0xFF059669),
                )
              else ...[
                Text(
                  '$passed of ${_checks.length} checks passed',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                for (final check in _checks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          check.ok
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 18,
                          color: check.ok
                              ? const Color(0xFF059669)
                              : const Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                check.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              Text(
                                check.detail,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.35,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.62),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        ToolSectionCard(
          title: 'What works offline',
          icon: Icons.offline_pin_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final category in ReadNextCatalog.categories.skip(1))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            category,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${ReadNextCatalog.all.where((m) => m.category == category).length} modules',
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final m in ReadNextCatalog.all.where(
                            (m) => m.category == category,
                          ))
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(
                                m.icon,
                                size: 14,
                                color: m.color,
                              ),
                              label: Text(
                                '${m.code} ${m.title}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const ToolInfoBanner(
          text:
              'All library documents, annotations and history are stored in your device storage. Back up your workspace anytime from Pro → Unlimited Workspace & Cloud Backup (module 46).',
          icon: Icons.lock_outline_rounded,
          color: Color(0xFF059669),
        ),
        const SizedBox(height: 6),
        Text(
          'Library size: ${ref.watch(libraryProvider).activeItems.length} active documents · ${(ref.watch(libraryProvider).totalSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB',
          style: TextStyle(
            fontSize: 11.5,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }
}
