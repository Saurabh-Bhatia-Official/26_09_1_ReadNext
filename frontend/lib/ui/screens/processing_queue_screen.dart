import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../state/document_provider.dart';
import '../../../state/queue_provider.dart';
import '../widgets/common/motion.dart';

class ProcessingQueueScreen extends ConsumerWidget {
  const ProcessingQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(queueProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Processing Queue'),
        actions: [
          if (queue.items.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.clear_all),
              label: const Text('Clear Completed'),
              onPressed: () =>
                  ref.read(queueProvider.notifier).clearCompleted(),
            ),
          const SizedBox(width: 16),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: queue.items.isEmpty
            ? Center(
                key: const ValueKey('queue-empty'),
                child: FadeSlideIn(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.1,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.checklist_rounded,
                          size: 52,
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Queue is Empty',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          'Active, pending, and completed operations will show their live progress here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Padding(
                key: const ValueKey('queue-list'),
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Active Tasks (${queue.activeCount})',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Completed: ${queue.completedCount}',
                              style: TextStyle(
                                color: const Color(0xFF10B981),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: ListView.builder(
                            itemCount: queue.items.length,
                            itemBuilder: (context, index) {
                              final item = queue.items[index];
                              final isCompleted =
                                  item.status == QueueItemStatus.completed;
                              final isFailed =
                                  item.status == QueueItemStatus.failed;
                              final isCancelled =
                                  item.status == QueueItemStatus.cancelled;
                              final isProcessing =
                                  item.status == QueueItemStatus.processing;

                              final statusColor = isCompleted
                                  ? const Color(0xFF10B981)
                                  : isFailed
                                  ? const Color(0xFFEF4444)
                                  : isCancelled
                                  ? const Color(0xFF94A3B8)
                                  : theme.colorScheme.primary;

                              return FadeSlideIn(
                                key: ValueKey('queue-${item.id}'),
                                delay: Duration(milliseconds: (index % 8) * 35),
                                duration: const Duration(milliseconds: 260),
                                child: HoverLift(
                                  hoverScale: 1.005,
                                  pressedScale: 0.995,
                                  lift: 2,
                                  glowColor: statusColor,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: theme.cardColor,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isProcessing
                                            ? statusColor.withValues(
                                                alpha: 0.45,
                                              )
                                            : theme.dividerColor,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: statusColor.withValues(
                                                  alpha: 0.14,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '${index + 1 < 10 ? "0" : ""}${index + 1}',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                  color: statusColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${item.operationName}  •  Started: '
                                                    '${item.createdAt.hour.toString().padLeft(2, "0")}:'
                                                    '${item.createdAt.minute.toString().padLeft(2, "0")}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: theme
                                                          .colorScheme
                                                          .onSurface
                                                          .withValues(
                                                            alpha: 0.6,
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isProcessing)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  right: 8,
                                                ),
                                                child: PulseDot(
                                                  color: statusColor,
                                                ),
                                              ),
                                            TweenAnimationBuilder<double>(
                                              tween: Tween(
                                                begin: 0,
                                                end: item.progress,
                                              ),
                                              duration: const Duration(
                                                milliseconds: 350,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              builder: (context, value, _) =>
                                                  Text(
                                                    '${(value * 100).toInt()}%',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                      color: statusColor,
                                                    ),
                                                  ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: item.progress > 0
                                                ? item.progress
                                                : null,
                                            color: isCompleted
                                                ? const Color(0xFF10B981)
                                                : isFailed
                                                ? const Color(0xFFEF4444)
                                                : null,
                                            minHeight: 6,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            if (item.outputPath != null)
                                              Expanded(
                                                child: Text(
                                                  'Output: ${item.outputPath}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Color(0xFF10B981),
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              )
                                            else if (item.errorMessage != null)
                                              Expanded(
                                                child: Text(
                                                  'Error: ${item.errorMessage}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Color(0xFFEF4444),
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              )
                                            else
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: statusColor.withValues(
                                                    alpha: 0.12,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  item.status.name
                                                      .toUpperCase(),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                    color: statusColor,
                                                  ),
                                                ),
                                              ),
                                            const Spacer(),
                                            if (!kIsWeb &&
                                                item.outputPath != null &&
                                                File(
                                                  item.outputPath!,
                                                ).existsSync()) ...[
                                              TextButton.icon(
                                                icon: const Icon(
                                                  Icons.open_in_new,
                                                  size: 16,
                                                ),
                                                label: const Text('Open File'),
                                                onPressed: () => ref
                                                    .read(
                                                      documentProvider.notifier,
                                                    )
                                                    .openFile(item.outputPath!),
                                              ),
                                            ],
                                            if (isProcessing)
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.cancel_outlined,
                                                  color: Color(0xFFEF4444),
                                                  size: 20,
                                                ),
                                                tooltip: 'Cancel Task',
                                                onPressed: () => ref
                                                    .read(
                                                      queueProvider.notifier,
                                                    )
                                                    .cancelTask(item.id),
                                              ),
                                            if (isCompleted ||
                                                isFailed ||
                                                isCancelled)
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 20,
                                                ),
                                                tooltip: 'Remove',
                                                onPressed: () => ref
                                                    .read(
                                                      queueProvider.notifier,
                                                    )
                                                    .removeItem(item.id),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
