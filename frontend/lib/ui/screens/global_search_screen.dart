import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database/app_database.dart';
import '../../data/models/recent_document.dart';
import '../../services/activity_log_service.dart';
import '../../state/library_provider.dart';
import '../../state/license_provider.dart';
import '../../state/shell_nav_provider.dart';
import '../widgets/tools/tool_common.dart';
import '../widgets/tools/tools_catalog.dart';

/// Module 05: Global Search across documents, tags, tools, recents and history.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _controller = TextEditingController();
  String _query = '';
  List<ActivityEntry> _activity = const [];
  List<RecentDocument> _recents = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    List<ActivityEntry> activity = const [];
    List<RecentDocument> recents = const [];
    try {
      activity = await ActivityLogService.load();
    } catch (_) {}
    try {
      recents = await AppDatabase.instance.getRecentDocuments();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _activity = activity;
      _recents = recents;
      _loading = false;
    });
  }

  bool _matches(String value) {
    if (_query.isEmpty) return false;
    return value.toLowerCase().contains(_query.toLowerCase());
  }

  Future<void> _openTool(ToolItem tool) async {
    final navigator = Navigator.of(context);
    await ToolsCatalog.openTool(
      context,
      ref,
      tool,
      onNavigateTab: (tab) => ref.read(shellNavProvider.notifier).select(tab),
      beforeOpen: navigator.pop,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final library = ref.watch(libraryProvider);
    final isPremium = ref.watch(licenseProvider.select((l) => l.isPremium));

    final tools = _query.isEmpty
        ? <ToolItem>[]
        : ToolsCatalog.allTools.where((t) {
            return t.searchText.contains(_query.toLowerCase());
          }).toList();

    final searchHits = _query.isEmpty
        ? <LibrarySearchHit>[]
        : ref.read(libraryProvider.notifier).searchItems(_query);

    final items = searchHits;

    final recents = _query.isEmpty
        ? <RecentDocument>[]
        : _recents.where((d) {
            return _matches(d.title) || _matches(d.path);
          }).toList();

    final activity = _query.isEmpty
        ? <ActivityEntry>[]
        : _activity.where((a) {
            return _matches(a.operation) ||
                _matches(a.title) ||
                _matches(a.detail ?? '') ||
                _matches(a.outputPath ?? '');
          }).toList();

    final totalHits =
        tools.length + items.length + recents.length + activity.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Global Search'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          TextField(
            key: const Key('global_search_field'),
            controller: _controller,
            autofocus: true,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(
              hintText:
                  'Search documents, tags, 50 tools and activity history…',
              prefixIcon: const Icon(Icons.manage_search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _controller.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              filled: true,
              fillColor: theme.cardColor,
            ),
          ),
          const SizedBox(height: 14),
          if (_query.isEmpty) ...[
            Text(
              'Search everything in ReadNext',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try searching for a document name, a tag like "work", a tool like "merge" or "OCR", or an export you saved earlier.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final suggestion in const [
                  'merge',
                  'compress',
                  'signature',
                  'OCR',
                  'invoice',
                  'sample',
                ])
                  ActionChip(
                    avatar: const Icon(Icons.search_rounded, size: 15),
                    label: Text(suggestion),
                    onPressed: () {
                      _controller.text = suggestion;
                      setState(() => _query = suggestion);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _countPill(
                  '${library.activeItems.length} library docs',
                  Icons.folder_outlined,
                ),
                const SizedBox(width: 8),
                _countPill(
                  '${ToolsCatalog.allTools.length} tools',
                  Icons.grid_view_rounded,
                ),
                const SizedBox(width: 8),
                _countPill(
                  '${_activity.length} history entries',
                  Icons.history_rounded,
                ),
              ],
            ),
          ] else ...[
            Text(
              _loading
                  ? 'Searching…'
                  : '$totalHits result${totalHits == 1 ? '' : 's'} for "$_query"',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (!_loading && totalHits == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: ToolEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No matches for "$_query"',
                  message:
                      'Try a shorter keyword, check the spelling, or search for one of the 50 tool names.',
                  action: FilledButton.tonal(
                    onPressed: () {
                      _controller.clear();
                      setState(() => _query = '');
                    },
                    child: const Text('Clear search'),
                  ),
                ),
              ),
            if (tools.isNotEmpty) ...[
              _sectionHeader('Tools & Modules', tools.length),
              for (final tool in tools.take(20))
                _ResultTile(
                  icon: tool.icon,
                  color: tool.color,
                  title: tool.title,
                  subtitle:
                      '${tool.codeLabel} · ${tool.category} · ${tool.isPro ? 'PRO' : 'FREE'} — ${tool.description}',
                  trailing: tool.isPro && !isPremium
                      ? const Icon(Icons.lock_outline_rounded, size: 17)
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openTool(tool),
                ),
              const SizedBox(height: 12),
            ],
            if (items.isNotEmpty) ...[
              _sectionHeader('Library & Offline PDF Text', items.length),
              for (final hit in items.take(20))
                _ResultTile(
                  icon: Icons.picture_as_pdf_outlined,
                  color: const Color(0xFF2563EB),
                  title: hit.item.title,
                  subtitle: [
                    '${hit.item.pageCount} pages · ${hit.item.sizeLabel}',
                    if (hit.item.tags.isNotEmpty) hit.item.tags.join(', '),
                    if (hit.snippet != null) 'Match: ${hit.snippet}',
                  ].join(' · '),
                  onTap: () {
                    Navigator.of(context).pop();
                    openPdfInViewer(context, ref, item: hit.item);
                  },
                ),
              const SizedBox(height: 12),
            ],
            if (recents.isNotEmpty) ...[
              _sectionHeader('Recent documents', recents.length),
              for (final doc in recents.take(10))
                _ResultTile(
                  icon: Icons.history_rounded,
                  color: const Color(0xFF0EA5E9),
                  title: doc.title,
                  subtitle: '${doc.pageCount} pages · ${doc.path}',
                  onTap: () {
                    Navigator.of(context).pop();
                    openPdfInViewer(context, ref, path: doc.path);
                  },
                ),
              const SizedBox(height: 12),
            ],
            if (activity.isNotEmpty) ...[
              _sectionHeader('Activity history', activity.length),
              for (final entry in activity.take(15))
                _ResultTile(
                  icon: Icons.task_alt_rounded,
                  color: const Color(0xFF059669),
                  title: '${entry.operation} · ${entry.title}',
                  subtitle:
                      '${entry.formattedTime}${entry.hasOutput ? ' · ${entry.outputPath}' : ''}',
                  onTap: () {
                    if (entry.hasOutput) {
                      openPdfInViewer(context, ref, path: entry.outputPath);
                    }
                  },
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, int count) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countPill(String text, IconData icon) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.primary),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _ResultTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        trailing: trailing,
      ),
    );
  }
}
