import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/file_service.dart';
import '../../../state/document_provider.dart';
import '../../../state/settings_provider.dart';
import '../widgets/common/motion.dart';
import '../widgets/tools/tool_common.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return DropTarget(
      onDragEntered: (details) => setState(() => _isDragging = true),
      onDragExited: (details) => setState(() => _isDragging = false),
      onDragDone: (details) async {
        setState(() => _isDragging = false);
        if (details.files.isNotEmpty) {
          final file = details.files.first;
          if (file.name.toLowerCase().endsWith('.pdf') ||
              file.path.toLowerCase().endsWith('.pdf')) {
            final bytes = await file.readAsBytes();
            if (bytes.isNotEmpty) {
              await ref.read(documentProvider.notifier).openPickedPdf(
                    PickedPdfFile(
                      name: file.name,
                      path: file.path.isEmpty ? null : file.path,
                      bytes: bytes,
                    ),
                  );
            } else if (file.path.isNotEmpty) {
              await ref.read(documentProvider.notifier).openFile(file.path);
            }
          }
        }
      },
      child: Container(
        color: theme.scaffoldBackgroundColor,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App Icon & Hero Header
                  FadeSlideIn(
                    scaleFrom: true,
                    child: Container(
                      width: 84,
                      height: 84,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accent, const Color(0xFF06B6D4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.32),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(21),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          AppConstants.appLogoIcon,
                          width: 78,
                          height: 78,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    child: Text(
                      AppConstants.appName,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  FadeSlideIn(
                    delay: const Duration(milliseconds: 100),
                    child: Text(
                      AppConstants.appTagline,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.65,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Quick feature chips
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 140),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: const [
                        _FeatureChip(
                          icon: Icons.bolt_rounded,
                          label: 'Instant local rendering',
                        ),
                        _FeatureChip(
                          icon: Icons.edit_note_rounded,
                          label: 'Annotate & markup',
                        ),
                        _FeatureChip(
                          icon: Icons.lock_outline_rounded,
                          label: '100% private',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 26),

                  // Dropzone Card
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 180),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 32,
                        horizontal: 24,
                      ),
                      decoration: BoxDecoration(
                        color: _isDragging
                            ? accent.withValues(alpha: 0.1)
                            : theme.cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isDragging ? accent : theme.dividerColor,
                          width: _isDragging ? 2.4 : 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _isDragging
                                ? accent.withValues(alpha: 0.25)
                                : Colors.black.withValues(alpha: 0.08),
                            blurRadius: _isDragging ? 24 : 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          AnimatedScale(
                            scale: _isDragging ? 1.16 : 1.0,
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: accent.withValues(
                                  alpha: _isDragging ? 0.2 : 0.1,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isDragging
                                    ? Icons.file_download
                                    : Icons.cloud_upload_outlined,
                                size: 36,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _isDragging
                                ? 'Drop PDF here to open'
                                : 'Drag & Drop PDF file here',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'or choose from local storage or bundled demonstration files',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              PressScale(
                                child: FilledButton.icon(
                                  onPressed: () async {
                                    final picked = await FileService
                                        .pickPdfFileWithData();
                                    if (picked != null && context.mounted) {
                                      await openPdfInViewer(
                                        context,
                                        ref,
                                        picked: picked,
                                        switchToViewerTab: false,
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.folder_open, size: 18),
                                  label: const Text('Open PDF File (Ctrl+O)'),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              PressScale(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    await ref
                                        .read(documentProvider.notifier)
                                        .openSample();
                                  },
                                  icon: const Icon(
                                    Icons.description_outlined,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Open Sample Specification PDF',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Recent Documents Section
                  if (settings.recentDocuments.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.history, size: 16, color: accent),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Recent Documents',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...settings.recentDocuments.take(5).toList().asMap().entries.map((
                      entry,
                    ) {
                      final doc = entry.value;
                      return FadeSlideIn(
                        key: ValueKey('welcome-recent-${doc.path}'),
                        delay: Duration(milliseconds: 200 + entry.key * 50),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: theme.cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: theme.dividerColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () async {
                                await openPdfInViewer(
                                  context,
                                  ref,
                                  path: doc.path,
                                  name: doc.title,
                                  switchToViewerTab: false,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.picture_as_pdf,
                                        color: accent,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            doc.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              Text(
                                                '${Formatters.formatBytes(doc.fileSize)} • ${doc.pageCount} pages',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: theme
                                                      .colorScheme
                                                      .onSurface
                                                      .withValues(alpha: 0.6),
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                'Last opened ${Formatters.formatDateShort(doc.lastOpened)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: theme
                                                      .colorScheme
                                                      .onSurface
                                                      .withValues(alpha: 0.45),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: doc.progress,
                                              minHeight: 4,
                                              backgroundColor: theme
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.12),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip: doc.isFavorite
                                          ? 'Remove from favorites'
                                          : 'Add to favorites',
                                      icon: Icon(
                                        doc.isFavorite
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        color: doc.isFavorite
                                            ? const Color(0xFFF59E0B)
                                            : null,
                                        size: 20,
                                      ),
                                      onPressed: () => ref
                                          .read(settingsProvider.notifier)
                                          .toggleFavorite(doc.path),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove from recent',
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                      ),
                                      onPressed: () => ref
                                          .read(settingsProvider.notifier)
                                          .removeRecentDocument(doc.path),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],

                  const SizedBox(height: 24),

                  // Shortcuts Footer
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _shortcutBadge(context, 'Ctrl + O', 'Open File'),
                      _shortcutBadge(context, 'Ctrl + S', 'Save / Export'),
                      _shortcutBadge(context, 'Ctrl + P', 'Print'),
                      _shortcutBadge(context, 'Ctrl + F', 'Search'),
                      _shortcutBadge(context, 'Ctrl + Z', 'Undo'),
                      _shortcutBadge(context, 'F5', 'Presentation'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcutBadge(BuildContext context, String keys, String label) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Text(
        '$keys: $label',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}
