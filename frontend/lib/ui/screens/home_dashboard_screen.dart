import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/readnext_modules.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/app_models.dart';
import '../../../data/models/recent_document.dart';
import '../../../services/file_service.dart';
import '../../../services/library_service.dart';
import '../../../state/backend_providers.dart';
import '../../../state/document_provider.dart';
import '../../../state/library_provider.dart';
import '../../../state/settings_provider.dart';
import 'global_search_screen.dart';
import 'library_screen.dart';
import '../widgets/common/motion.dart';
import '../widgets/dialogs/premium_upgrade_dialog.dart';
import '../widgets/tools/compress_tool_view.dart';
import '../widgets/tools/converter_tool_view.dart';
import '../widgets/tools/merge_tool_view.dart';
import '../widgets/tools/ocr_tool_view.dart';
import '../widgets/tools/split_tool_view.dart';
import '../widgets/tools/tool_common.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  final void Function(int tabIndex)? onNavigateTab;
  const HomeDashboardScreen({super.key, this.onNavigateTab});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsState = ref.watch(settingsProvider);
    final libraryState = ref.watch(libraryProvider);
    final dashConfig = settingsState.dashboardConfig;
    final activity = settingsState.readingActivity;

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    final recent = settingsState.recentDocuments;
    final activeDocs = libraryState.activeItems;
    final totalDocs = activeDocs.isNotEmpty ? activeDocs.length : recent.length;
    final favoriteCount = activeDocs.isNotEmpty
        ? libraryState.favoriteItems.length
        : recent.where((d) => d.isFavorite).length;
    final totalPages = activeDocs.isNotEmpty
        ? activeDocs.fold<int>(0, (sum, d) => sum + d.pageCount)
        : recent.fold<int>(0, (sum, d) => sum + d.pageCount);

    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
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
            widget.onNavigateTab?.call(2); // Switch to Viewer
          }
        }
      },
      child: Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 32,
            vertical: isMobile ? 16 : 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner + Global Search + Customize Dashboard
              FadeSlideIn(
                child: _buildHero(context, settingsState, isMobile),
              ),

              const SizedBox(height: 16),

              // Top Action Bar: Global Search & Customize Dashboard (Modules 9 & 10)
              FadeSlideIn(
                delay: const Duration(milliseconds: 50),
                child: _buildDashboardControlBar(context, dashConfig, isMobile),
              ),

              // Reminder Banner if due (Module 44)
              if (settingsState.isReminderDueNow) ...[
                const SizedBox(height: 14),
                _buildReminderBanner(context, activity),
              ],

              // Workspace / Library Quick Navigation (Module 8)
              if (dashConfig.showWorkspaceNav) ...[
                const SizedBox(height: 18),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 65),
                  child: _buildWorkspaceNavigation(context, libraryState),
                ),
              ],

              // Reading Statistics Row (Module 5)
              if (dashConfig.showReadingStats) ...[
                const SizedBox(height: 18),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 80),
                  child: _buildStatsRow(
                    context,
                    isMobile,
                    totalDocs,
                    favoriteCount,
                    totalPages,
                  ),
                ),
              ],

              // Daily Activity, Reading Progress & Goals (Modules 4, 6, 44)
              if (dashConfig.showDailyActivity ||
                  dashConfig.showReadingProgress ||
                  dashConfig.showGoalsWidget) ...[
                const SizedBox(height: 20),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 105),
                  child: _buildActivityAndGoalsRow(
                    context,
                    isMobile,
                    dashConfig,
                    activity,
                    activeDocs,
                  ),
                ),
              ],

              // Drag & Drop Intake Box
              if (dashConfig.showDragDrop) ...[
                const SizedBox(height: 20),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 140),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 18,
                      horizontal: 20,
                    ),
                    decoration: BoxDecoration(
                      color: _isDragging
                          ? theme.colorScheme.primary.withValues(alpha: 0.1)
                          : theme.cardColor,
                      border: Border.all(
                        color: _isDragging
                            ? theme.colorScheme.primary
                            : theme.dividerColor,
                        width: _isDragging ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: _isDragging
                          ? [
                              BoxShadow(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.2,
                                ),
                                blurRadius: 18,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedScale(
                          scale: _isDragging ? 1.18 : 1.0,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            _isDragging
                                ? Icons.file_download_done
                                : Icons.file_upload_outlined,
                            size: 26,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            _isDragging
                                ? 'Release to open the PDF instantly'
                                : 'Drag and drop PDF files anywhere here to open instantly',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.82,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // Quick Actions Section (Module 2)
              if (dashConfig.showQuickActions) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Quick Actions',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.apps, size: 18),
                    label: const Text('View All Tools'),
                    onPressed: () => widget.onNavigateTab?.call(1),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Grid of 8 PRD Quick Actions
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 280,
                  mainAxisExtent: 104,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                children: [
                  _buildToolTile(
                    index: 0,
                    title: 'Merge PDF',
                    subtitle: 'Combine multiple PDFs into one',
                    icon: Icons.call_merge,
                    color: const Color(0xFF3B82F6),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MergeToolView()),
                    ),
                  ),
                  _buildToolTile(
                    index: 1,
                    title: 'Split PDF',
                    subtitle: 'Split by pages or ranges',
                    icon: Icons.call_split,
                    color: const Color(0xFF22C55E),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SplitToolView()),
                    ),
                  ),
                  _buildToolTile(
                    index: 2,
                    title: 'Compress PDF',
                    subtitle: 'Reduce document file size',
                    icon: Icons.compress,
                    color: const Color(0xFF06B6D4),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CompressToolView(),
                      ),
                    ),
                  ),
                  _buildToolTile(
                    index: 3,
                    title: 'Convert PDF',
                    subtitle: 'PDF to Word, Excel & PPT',
                    icon: Icons.sync_alt,
                    color: const Color(0xFFA855F7),
                    isPro: true,
                    onTap: () async {
                      final granted = await ensureProAccess(
                        context,
                        ref,
                        module: ReadNextCatalog.byId('pdf_to_office'),
                      );
                      if (!granted || !context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const ConverterToolView(initialTabIndex: 2),
                        ),
                      );
                    },
                  ),
                  _buildToolTile(
                    index: 4,
                    title: 'Edit PDF',
                    subtitle: 'Annotations, drawings & forms',
                    icon: Icons.edit_note,
                    color: const Color(0xFFF59E0B),
                    onTap: () => widget.onNavigateTab?.call(2), // Viewer
                  ),
                  _buildToolTile(
                    index: 5,
                    title: 'OCR Text',
                    subtitle: 'Extract text from scanned PDFs',
                    icon: Icons.document_scanner,
                    color: const Color(0xFFEC4899),
                    isPro: true,
                    onTap: () async {
                      final granted = await ensureProAccess(
                        context,
                        ref,
                        module: ReadNextCatalog.byId('smart_ocr'),
                      );
                      if (!granted || !context.mounted) return;
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const OcrToolView()),
                      );
                    },
                  ),
                  _buildToolTile(
                    index: 6,
                    title: 'PDF to Image',
                    subtitle: 'Extract PNG, JPG, or WEBP',
                    icon: Icons.photo_library_outlined,
                    color: const Color(0xFF8B5CF6),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const ConverterToolView(initialTabIndex: 0),
                      ),
                    ),
                  ),
                  _buildToolTile(
                    index: 7,
                    title: 'Image to PDF',
                    subtitle: 'Create PDF from image files',
                    icon: Icons.add_photo_alternate_outlined,
                    color: const Color(0xFF4F46E5),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const ConverterToolView(initialTabIndex: 1),
                      ),
                    ),
                  ),
                ],
              ),

              ],

              const SizedBox(height: 32),

              // Recent Files Section (Module 3)
              if (dashConfig.showRecentDocuments) ...[
                Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Recent Documents',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (settingsState.recentDocuments.isNotEmpty)
                    TextButton.icon(
                      icon: const Icon(Icons.arrow_forward, size: 16),
                      iconAlignment: IconAlignment.end,
                      label: const Text('View All'),
                      onPressed: () =>
                          widget.onNavigateTab?.call(4), // Recent tab
                    ),
                ],
              ),
              const SizedBox(height: 10),

              if (settingsState.recentDocuments.isEmpty)
                FadeSlideIn(
                  delay: const Duration(milliseconds: 160),
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.1,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.history,
                              size: 32,
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No recent documents yet',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Opened and processed files will appear here for fast access.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                ...settingsState.recentDocuments
                    .take(5)
                    .toList()
                    .asMap()
                    .entries
                    .map((entry) {
                      return FadeSlideIn(
                        key: ValueKey('recent-${entry.value.path}'),
                        delay: Duration(milliseconds: 120 + entry.key * 50),
                        child: _buildRecentFileCard(
                          context,
                          entry.value,
                          entry.key,
                        ),
                      );
                    }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardControlBar(
    BuildContext context,
    DashboardConfig config,
    bool isMobile,
  ) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const GlobalSearchScreen()),
          ),
          child: Container(
            width: isMobile ? double.infinity : 360,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Search PDFs, offline text, tags & tools…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.file_upload_outlined, size: 17),
              label: const Text('Import PDFs'),
              onPressed: () async {
                final count = await ref
                    .read(libraryProvider.notifier)
                    .importDocuments();
                if (context.mounted && count > 0) {
                  showToolSnack(
                    context,
                    'Imported $count PDF${count == 1 ? '' : 's'} into Library.',
                  );
                }
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.dashboard_customize_outlined, size: 17),
              label: const Text('Customize'),
              onPressed: () => _openCustomizeDashboard(context, config),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReminderBanner(
    BuildContext context,
    ReadingActivitySummary activity,
  ) {
    final remaining =
        (activity.goal.dailyPagesTarget - activity.todayPages).clamp(0, 999);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.notifications_active_outlined,
            color: Color(0xFFD97706),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Daily Reading Reminder: $remaining more page(s) to reach today\'s goal of ${activity.goal.dailyPagesTarget} pages.',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => widget.onNavigateTab?.call(2),
            child: const Text('Resume'),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceNavigation(
    BuildContext context,
    LibraryState library,
  ) {
    final theme = Theme.of(context);
    final navItems = [
      (
        label: 'My Library',
        count: '${library.activeItems.length}',
        icon: Icons.folder_special_outlined,
        color: const Color(0xFF2563EB),
        section: LibrarySection.library,
      ),
      (
        label: 'Favorites',
        count: '${library.favoriteItems.length}',
        icon: Icons.star_outline_rounded,
        color: const Color(0xFFEAB308),
        section: LibrarySection.favorites,
      ),
      (
        label: 'Tags',
        count: '${library.allTags.length}',
        icon: Icons.sell_outlined,
        color: const Color(0xFF14B8A6),
        section: LibrarySection.tags,
      ),
      (
        label: 'Trash',
        count: '${library.trashedItems.length}',
        icon: Icons.delete_outline_rounded,
        color: const Color(0xFFEF4444),
        section: LibrarySection.trash,
      ),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final item in navItems)
          ActionChip(
            avatar: Icon(item.icon, size: 17, color: item.color),
            label: Text(
              '${item.label} (${item.count})',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LibraryScreen(section: item.section),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActivityAndGoalsRow(
    BuildContext context,
    bool isMobile,
    DashboardConfig config,
    ReadingActivitySummary activity,
    List<LibraryItem> activeDocs,
  ) {
    final theme = Theme.of(context);
    final goal = activity.goal;
    final pageRatio = goal.dailyPagesTarget > 0
        ? (activity.todayPages / goal.dailyPagesTarget).clamp(0.0, 1.0)
        : 0.0;
    final todayMins = (activity.todaySeconds / 60).round();

    final inProgress = activeDocs
        .where((d) => d.pageCount > 0 && d.lastPage > 1)
        .toList();

    final cards = <Widget>[];
    if (config.showDailyActivity || config.showGoalsWidget) {
      cards.add(
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.local_fire_department_outlined,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Daily Activity & Reading Goal',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openGoalsDialog(context, goal),
                    child: const Text('Set Goal'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${activity.todayPages} / ${goal.dailyPagesTarget} pages today · $todayMins / ${goal.dailyMinutesTarget} min',
                style: TextStyle(
                  fontSize: 12.5,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: pageRatio,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                goal.reminderEnabled
                    ? 'Reminder active at ${goal.reminderHour.toString().padLeft(2, '0')}:${goal.reminderMinute.toString().padLeft(2, '0')}'
                    : 'Total read: ${activity.totalPagesRead} pages across ${activity.sessions.length} session(s)',
                style: TextStyle(
                  fontSize: 11.5,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (config.showReadingProgress) {
      cards.add(
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.auto_stories_outlined,
                    size: 18,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Reading Progress',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Text(
                    '${inProgress.length} active',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (inProgress.isEmpty)
                Text(
                  'Open any PDF in the Viewer — your last page and completion % will automatically resume here.',
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                  ),
                )
              else
                for (final doc in inProgress.take(2)) ...[
                  InkWell(
                    onTap: () => openPdfInViewer(context, ref, item: doc),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  doc.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                'p.${doc.lastPage}/${doc.pageCount} (${(doc.readingProgress * 100).round()}%)',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: doc.readingProgress.clamp(0.0, 1.0),
                              minHeight: 5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
            ],
          ),
        ),
      );
    }

    if (cards.isEmpty) return const SizedBox.shrink();
    if (isMobile || cards.length == 1) {
      return Column(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            cards[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 14),
        Expanded(child: cards[1]),
      ],
    );
  }

  Future<void> _openCustomizeDashboard(
    BuildContext context,
    DashboardConfig current,
  ) async {
    var draft = current;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Customize Dashboard'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    title: const Text('Workspace Navigation'),
                    value: draft.showWorkspaceNav,
                    onChanged: (v) =>
                        setS(() => draft = draft.copyWith(showWorkspaceNav: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Reading Statistics'),
                    value: draft.showReadingStats,
                    onChanged: (v) =>
                        setS(() => draft = draft.copyWith(showReadingStats: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Daily Activity & Goals'),
                    value: draft.showDailyActivity,
                    onChanged: (v) =>
                        setS(() => draft = draft.copyWith(showDailyActivity: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Reading Progress'),
                    value: draft.showReadingProgress,
                    onChanged: (v) => setS(
                      () => draft = draft.copyWith(showReadingProgress: v),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Drag & Drop Zone'),
                    value: draft.showDragDrop,
                    onChanged: (v) =>
                        setS(() => draft = draft.copyWith(showDragDrop: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Quick Actions'),
                    value: draft.showQuickActions,
                    onChanged: (v) =>
                        setS(() => draft = draft.copyWith(showQuickActions: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Recent Documents'),
                    value: draft.showRecentDocuments,
                    onChanged: (v) => setS(
                      () => draft = draft.copyWith(showRecentDocuments: v),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(settingsProvider.notifier)
                    .setDashboardConfig(draft);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save Layout'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openGoalsDialog(
    BuildContext context,
    ReadingGoalModel goal,
  ) async {
    final pagesCtrl = TextEditingController(text: '${goal.dailyPagesTarget}');
    final minsCtrl = TextEditingController(text: '${goal.dailyMinutesTarget}');
    final docsCtrl = TextEditingController(text: '${goal.weeklyDocsTarget}');
    bool reminder = goal.reminderEnabled;
    int hour = goal.reminderHour;
    int minute = goal.reminderMinute;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Reading Goals & Reminders'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pagesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily pages target',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: minsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily minutes target',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: docsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Weekly documents target',
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Daily reading reminder'),
                  subtitle: Text(
                    'Remind at ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
                  ),
                  value: reminder,
                  onChanged: (v) => setS(() => reminder = v),
                ),
                if (reminder)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.access_time, size: 16),
                      label: const Text('Pick reminder time'),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay(hour: hour, minute: minute),
                        );
                        if (picked != null) {
                          setS(() {
                            hour = picked.hour;
                            minute = picked.minute;
                          });
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final updated = goal.copyWith(
                  dailyPagesTarget: int.tryParse(pagesCtrl.text.trim()) ?? 20,
                  dailyMinutesTarget: int.tryParse(minsCtrl.text.trim()) ?? 30,
                  weeklyDocsTarget: int.tryParse(docsCtrl.text.trim()) ?? 3,
                  reminderEnabled: reminder,
                  reminderHour: hour,
                  reminderMinute: minute,
                );
                await ref
                    .read(settingsProvider.notifier)
                    .saveReadingGoal(updated);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save Goal'),
            ),
          ],
        ),
      ),
    );
    pagesCtrl.dispose();
    minsCtrl.dispose();
    docsCtrl.dispose();
  }

  Widget _buildHero(
    BuildContext context,
    SettingsState settings,
    bool isMobile,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = settings.accent.color;
    final primary = theme.colorScheme.primary;

    final List<Color> gradientColors = isDark
        ? [
            const Color(0xFF0B1220),
            Color.lerp(const Color(0xFF12213F), accent, 0.28)!,
            Color.lerp(const Color(0xFF0B1220), accent, 0.42)!,
          ]
        : [
            Color.lerp(Colors.white, accent, 0.12)!,
            Color.lerp(Colors.white, accent, 0.3)!,
            Color.lerp(Colors.white, accent, 0.5)!,
          ];

    final titleColor = isDark ? Colors.white : const Color(0xFF0B1220);
    final subtitleColor = isDark
        ? Colors.white.withValues(alpha: 0.8)
        : const Color(0xFF0B1220).withValues(alpha: 0.72);

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : accent.withValues(alpha: 0.25),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isDark ? 0.3 : 0.22),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Ambient light blobs for depth
          Positioned(
            right: -40,
            top: -60,
            child: AmbientGlow(
              color: accent.withValues(alpha: 0.9),
              size: 230,
              opacity: isDark ? 0.55 : 0.35,
            ),
          ),
          Positioned(
            right: 140,
            bottom: -80,
            child: AmbientGlow(
              color: const Color(0xFF06B6D4),
              size: 190,
              opacity: isDark ? 0.35 : 0.25,
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isMobile ? 18 : 26),
            child: LayoutBuilder(
              builder: (context, heroConstraints) {
                final isNarrow = heroConstraints.maxWidth < 650;
                return Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            AppConstants.appLogoIcon,
                            width: 56,
                            height: 56,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 16),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth:
                                (heroConstraints.maxWidth -
                                        (isNarrow ? 80 : 250))
                                    .clamp(150.0, 600.0),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppConstants.appName,
                                style: TextStyle(
                                  fontSize: isMobile ? 24 : 27,
                                  fontWeight: FontWeight.w800,
                                  color: titleColor,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppConstants.appTagline,
                                style: TextStyle(
                                  color: subtitleColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Developed by ${AppConstants.developerName} • 100% Offline & Local Processing',
                                style: TextStyle(
                                  color: subtitleColor.withValues(alpha: 0.72),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.white.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : accent.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 14,
                                color: isDark
                                    ? const Color(0xFF7DD3FC)
                                    : primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Private by design',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF0B1220),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PressScale(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark
                                  ? Colors.white
                                  : const Color(0xFF0B1220),
                              foregroundColor: isDark
                                  ? const Color(0xFF0B1220)
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.folder_open, size: 18),
                            label: const Text(
                              'Open PDF File',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            onPressed: () async {
                              final picked =
                                  await FileService.pickPdfFileWithData();
                              if (picked != null && context.mounted) {
                                final opened = await openPdfInViewer(
                                  context,
                                  ref,
                                  picked: picked,
                                  switchToViewerTab: false,
                                );
                                if (opened) {
                                  widget.onNavigateTab?.call(2);
                                }
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(
    BuildContext context,
    bool isMobile,
    int docs,
    int favorites,
    int pages,
  ) {
    final theme = Theme.of(context);
    final stats = <_StatData>[
      _StatData(
        'Documents',
        docs,
        Icons.library_books_outlined,
        theme.colorScheme.primary,
      ),
      _StatData(
        'Favorites',
        favorites,
        Icons.star_outline_rounded,
        const Color(0xFFF59E0B),
      ),
      _StatData(
        'Pages indexed',
        pages,
        Icons.menu_book_outlined,
        const Color(0xFF10B981),
      ),
      _StatData(
        'Offline modules',
        ReadNextCatalog.all.length,
        Icons.handyman_outlined,
        const Color(0xFF8B5CF6),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = isMobile
            ? (constraints.maxWidth - 12) / 2
            : (constraints.maxWidth - 36) / 4;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: stats.asMap().entries.map((entry) {
            final s = entry.value;
            return SizedBox(
              width: cardWidth.clamp(140.0, 400.0),
              child: HoverLift(
                hoverScale: 1.02,
                lift: 3,
                glowColor: s.color,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: s.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(s.icon, size: 19, color: s.color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedCounter(
                              value: s.value,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildToolTile({
    required int index,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool isPro = false,
  }) {
    final theme = Theme.of(context);

    return FadeSlideIn(
      delay: Duration(milliseconds: 120 + index * 45),
      child: HoverLift(
        onTap: onTap,
        glowColor: color,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.22),
                      color.withValues(alpha: 0.1),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: 0.25)),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isPro) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'PRO',
                              style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.62,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentFileCard(
    BuildContext context,
    RecentDocument doc,
    int index,
  ) {
    final theme = Theme.of(context);
    final sizeStr = Formatters.formatFileSize(doc.fileSize);
    final timeStr = Formatters.formatDate(doc.lastOpened);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: theme.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            final opened = await openPdfInViewer(
              context,
              ref,
              path: doc.path,
              name: doc.title,
              switchToViewerTab: false,
            );
            if (opened) {
              widget.onNavigateTab?.call(2); // Viewer
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.picture_as_pdf,
                    color: Color(0xFFEF4444),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                      Text(
                        '$sizeStr • ${doc.pageCount} pages • Last opened: $timeStr',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.62,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: doc.isFavorite
                      ? 'Remove from favorites'
                      : 'Add to favorites',
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, anim) =>
                        ScaleTransition(scale: anim, child: child),
                    child: Icon(
                      doc.isFavorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      key: ValueKey(doc.isFavorite),
                      color: doc.isFavorite ? const Color(0xFFF59E0B) : null,
                    ),
                  ),
                  onPressed: () => ref
                      .read(settingsProvider.notifier)
                      .toggleFavorite(doc.path),
                ),
                IconButton(
                  tooltip: 'Remove from recent',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => ref
                      .read(settingsProvider.notifier)
                      .removeRecentDocument(doc.path),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatData {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _StatData(this.label, this.value, this.icon, this.color);
}
