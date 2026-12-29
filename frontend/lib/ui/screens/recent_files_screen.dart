import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/recent_document.dart';
import '../../../state/library_provider.dart';
import '../../../state/settings_provider.dart';
import '../widgets/common/motion.dart';
import '../widgets/tools/tool_common.dart';

class RecentFilesScreen extends ConsumerStatefulWidget {
  final void Function(int tabIndex)? onNavigateTab;
  const RecentFilesScreen({super.key, this.onNavigateTab});

  @override
  ConsumerState<RecentFilesScreen> createState() => _RecentFilesScreenState();
}

class _RecentFilesScreenState extends ConsumerState<RecentFilesScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showFavoritesOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsState = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    final query = _searchController.text.trim().toLowerCase();
    final filtered = settingsState.recentDocuments.where((doc) {
      if (_showFavoritesOnly && !doc.isFavorite) return false;
      if (query.isNotEmpty) {
        return doc.title.toLowerCase().contains(query) ||
            doc.path.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    final favoritesCount = settingsState.recentDocuments
        .where((d) => d.isFavorite)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recent Documents'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              avatar: Icon(
                _showFavoritesOnly
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                size: 16,
                color: _showFavoritesOnly
                    ? theme.colorScheme.onPrimary
                    : const Color(0xFFF59E0B),
              ),
              label: Text('Favorites ($favoritesCount)'),
              selected: _showFavoritesOnly,
              onSelected: (val) => setState(() => _showFavoritesOnly = val),
            ),
          ),
          if (settingsState.recentDocuments.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.clear_all_rounded, size: 18),
              label: const Text('Clear History'),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Clear reading history?'),
                    content: const Text(
                      'This clears your Recent Documents list without deleting any PDF files.',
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
                if (confirm == true) {
                  await ref
                      .read(settingsProvider.notifier)
                      .clearRecentDocuments();
                  await ref
                      .read(libraryProvider.notifier)
                      .clearReadingHistory();
                }
              },
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search Bar
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search recent documents by filename or path...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () =>
                            setState(() => _searchController.clear()),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Result summary
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                '${filtered.length} of ${settingsState.recentDocuments.length} documents',
                key: ValueKey(
                  '${filtered.length}-${settingsState.recentDocuments.length}',
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ),

            const SizedBox(height: 6),

            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: FadeSlideIn(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.1,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _showFavoritesOnly
                                    ? Icons.star_border_rounded
                                    : Icons.folder_open,
                                size: 40,
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _searchController.text.isNotEmpty
                                  ? 'No documents match your query'
                                  : _showFavoritesOnly
                                  ? 'No favorite documents yet'
                                  : 'No recent documents found',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Open a PDF from the Home tab and it will show up here.',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                            if (_searchController.text.isNotEmpty ||
                                _showFavoritesOnly) ...[
                              const SizedBox(height: 10),
                              TextButton.icon(
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Clear filters'),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _showFavoritesOnly = false);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final doc = filtered[index];
                        return FadeSlideIn(
                          key: ValueKey('recent-card-${doc.path}'),
                          delay: Duration(milliseconds: (index % 10) * 35),
                          duration: const Duration(milliseconds: 260),
                          child: _buildRecentCard(context, doc),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentCard(BuildContext context, RecentDocument doc) {
    final theme = Theme.of(context);
    final sizeStr = Formatters.formatFileSize(doc.fileSize);
    final timeStr = Formatters.formatDate(doc.lastOpened);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: HoverLift(
        hoverScale: 1.01,
        pressedScale: 0.99,
        lift: 2,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFFEF4444).withValues(alpha: 0.22),
                            const Color(0xFFEF4444).withValues(alpha: 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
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
                              fontWeight: FontWeight.w700,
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
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            doc.path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.42,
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
                          color: doc.isFavorite
                              ? const Color(0xFFF59E0B)
                              : null,
                        ),
                      ),
                      onPressed: () => ref
                          .read(settingsProvider.notifier)
                          .toggleFavorite(doc.path),
                    ),
                    IconButton(
                      tooltip: 'Remove from recent',
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: Color(0xFFEF4444),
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
      ),
    );
  }
}
