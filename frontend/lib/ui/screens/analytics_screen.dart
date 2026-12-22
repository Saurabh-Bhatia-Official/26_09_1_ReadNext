import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/activity_log_service.dart';
import '../widgets/tools/tool_common.dart';

/// Module 48: Advanced Analytics & History.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  List<ActivityEntry> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entries = await ActivityLogService.load();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _entries.length;
    final successes = _entries.where((e) => e.success).length;
    final outputs = _entries.where((e) => e.hasOutput).length;
    final successRate = total == 0 ? 0.0 : successes / total;

    // Count per operation.
    final operationCounts = <String, int>{};
    for (final entry in _entries) {
      operationCounts[entry.operation] =
          (operationCounts[entry.operation] ?? 0) + 1;
    }
    final sortedOps = operationCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxCount = sortedOps.isEmpty ? 1 : sortedOps.first.value;

    // Active days in the last 14 days.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dayCounts = <DateTime, int>{};
    for (final entry in _entries) {
      final local = entry.timestamp.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (today.difference(day).inDays < 14 && !day.isAfter(today)) {
        dayCounts[day] = (dayCounts[day] ?? 0) + 1;
      }
    }
    final days = List.generate(
      14,
      (i) => today.subtract(Duration(days: 13 - i)),
    );
    final maxDay = dayCounts.values.isEmpty
        ? 1
        : dayCounts.values.reduce((a, b) => a > b ? a : b);
    final activeDays = dayCounts.keys.length;

    return ToolScaffold(
      title: 'Advanced Analytics & History',
      subtitle:
          'Understand how you use ReadNext with workspace usage statistics, operation breakdowns and a 14-day activity chart.',
      icon: Icons.insights_outlined,
      accent: const Color(0xFF4F46E5),
      actions: [
        IconButton(
          tooltip: 'Refresh analytics',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: ToolStatTile(
                  label: 'Total operations',
                  value: '$total',
                  icon: Icons.bolt_rounded,
                  color: const Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ToolStatTile(
                  label: 'Success rate',
                  value: '${(successRate * 100).round()}%',
                  icon: Icons.verified_rounded,
                  color: const Color(0xFF059669),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ToolStatTile(
                  label: 'Saved outputs',
                  value: '$outputs',
                  icon: Icons.save_alt_rounded,
                  color: const Color(0xFF0EA5E9),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ToolStatTile(
                  label: 'Active days (14d)',
                  value: '$activeDays',
                  icon: Icons.calendar_today_rounded,
                  color: const Color(0xFFF59E0B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (total == 0)
            ToolEmptyState(
              icon: Icons.insights_outlined,
              title: 'No activity to analyse yet',
              message:
                  'Use any tool — merge, split, convert, watermark or export — and your usage charts will build up here automatically.',
              action: FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('Open Tools Hub'),
              ),
            )
          else ...[
            ToolSectionCard(
              title: 'Operations by tool',
              icon: Icons.bar_chart_rounded,
              child: Column(
                children: [
                  for (final op in sortedOps.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  op.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${op.value}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: op.value / maxCount,
                              minHeight: 8,
                              backgroundColor: theme.colorScheme.primary
                                  .withValues(alpha: 0.1),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            ToolSectionCard(
              title: 'Last 14 days',
              icon: Icons.calendar_month_rounded,
              child: SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final day in days)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Tooltip(
                            message:
                                '${day.day}/${day.month}: ${dayCounts[day] ?? 0} operation(s)',
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${dayCounts[day] ?? 0}',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 350),
                                  curve: Curves.easeOutCubic,
                                  height: 8 +
                                      88 *
                                          ((dayCounts[day] ?? 0) / maxDay)
                                              .clamp(0.0, 1.0),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors:
                                          (dayCounts[day] ?? 0) > 0
                                          ? const [
                                              Color(0xFF6366F1),
                                              Color(0xFF06B6D4),
                                            ]
                                          : [
                                              theme.dividerColor.withValues(
                                                alpha: 0.5,
                                              ),
                                              theme.dividerColor.withValues(
                                                alpha: 0.5,
                                              ),
                                            ],
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  day.day.toString(),
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            ToolSectionCard(
              title: 'Recent activity',
              icon: Icons.history_rounded,
              child: Column(
                children: [
                  for (final entry in _entries.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(
                            entry.success
                                ? Icons.check_circle_rounded
                                : Icons.error_outline_rounded,
                            size: 17,
                            color: entry.success
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${entry.operation} · ${entry.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            entry.formattedTime,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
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
      ],
    );
  }
}
