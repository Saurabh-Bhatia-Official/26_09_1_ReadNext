import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../state/license_provider.dart';
import '../widgets/common/motion.dart';
import '../widgets/tools/small_tool_tile.dart';
import '../widgets/tools/tools_catalog.dart';

class ToolsHubScreen extends ConsumerStatefulWidget {
  final void Function(int tabIndex)? onNavigateTab;
  const ToolsHubScreen({super.key, this.onNavigateTab});

  @override
  ConsumerState<ToolsHubScreen> createState() => _ToolsHubScreenState();
}

class _ToolsHubScreenState extends ConsumerState<ToolsHubScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _selectedCategory = 'All';
  String _tierFilter = 'All'; // All · Free · Pro
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<ToolItem> _getFilteredTools() {
    final query = _searchQuery.trim().toLowerCase();
    return ToolsCatalog.allTools.where((tool) {
      final matchesCategory =
          _selectedCategory == 'All' || tool.category == _selectedCategory;
      final matchesTier = switch (_tierFilter) {
        'Free' => !tool.isPro,
        'Pro' => tool.isPro,
        _ => true,
      };
      final matchesQuery = query.isEmpty || tool.searchText.contains(query);
      return matchesCategory && matchesTier && matchesQuery;
    }).toList();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedCategory = 'All';
      _tierFilter = 'All';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredTools = _getFilteredTools();
    final isPremium = ref.watch(
      licenseProvider.select((state) => state.isPremium),
    );

    final searchField = TextField(
      key: const Key('tools_hub_search'),
      controller: _searchController,
      onChanged: (val) => setState(() => _searchQuery = val.trim()),
      decoration: InputDecoration(
        hintText: 'Search 50 modules (e.g. merge, OCR, redact)…',
        hintStyle: TextStyle(
          fontSize: 12,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
        ),
        prefixIcon: const Icon(Icons.search, size: 18),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, size: 16),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
        filled: true,
        fillColor: theme.cardColor,
      ),
      style: const TextStyle(fontSize: 13),
    );

    final brandIcon = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF2563EB), Color(0xFF06B6D4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Icon(Icons.grid_view, color: Colors.white, size: 20),
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Bar / Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(
                  bottom: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.3),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, headerConstraints) {
                      final isNarrow = headerConstraints.maxWidth < 620;

                      final titleBlock = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ReadNext Tools Hub',
                            style:
                                (isNarrow
                                        ? theme.textTheme.titleMedium
                                        : theme.textTheme.titleLarge)
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: -0.3,
                                    ),
                          ),
                          Text(
                            'All 50 modules · 35 Free + 15 Pro',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ],
                      );

                      final planChip = Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (isPremium
                                      ? const Color(0xFFF59E0B)
                                      : theme.colorScheme.onSurface)
                                  .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPremium
                                  ? Icons.workspace_premium_rounded
                                  : Icons.lock_open_rounded,
                              size: 13,
                              color: isPremium
                                  ? const Color(0xFFD97706)
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.65,
                                    ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isPremium ? 'PRO unlocked' : 'Free plan',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: isPremium
                                    ? const Color(0xFFD97706)
                                    : theme.colorScheme.onSurface.withValues(
                                        alpha: 0.65,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      );

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                brandIcon,
                                const SizedBox(width: 12),
                                Expanded(child: titleBlock),
                                const SizedBox(width: 8),
                                planChip,
                              ],
                            ),
                            const SizedBox(height: 12),
                            searchField,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          brandIcon,
                          const SizedBox(width: 12),
                          titleBlock,
                          const SizedBox(width: 12),
                          planChip,
                          const Spacer(),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: searchField,
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 14),

                  // Tier filter (All / Free / Pro)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final tier in const ['All', 'Free', 'Pro'])
                        ChoiceChip(
                          key: Key('tools_tier_$tier'),
                          avatar: tier == 'Pro'
                              ? Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 15,
                                  color: _tierFilter == tier
                                      ? theme.colorScheme.onPrimary
                                      : const Color(0xFFD97706),
                                )
                              : null,
                          label: Text(switch (tier) {
                            'Free' => 'Free (${ToolsCatalog.freeTools.length})',
                            'Pro' => 'Pro (${ToolsCatalog.proTools.length})',
                            _ => 'All (${ToolsCatalog.allTools.length})',
                          }),
                          selected: _tierFilter == tier,
                          onSelected: (_) => setState(() => _tierFilter = tier),
                        ),
                      Container(
                        width: 1,
                        height: 22,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        color: theme.dividerColor.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Filter Categories Row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ToolsCatalog.categories.map((cat) {
                        final isSelected = _selectedCategory == cat;

                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: FilterChip(
                            selected: isSelected,
                            label: Text(cat),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? theme.colorScheme.onPrimary
                                  : theme.colorScheme.onSurface,
                            ),
                            selectedColor: theme.colorScheme.primary,
                            backgroundColor: theme.cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : theme.dividerColor.withValues(alpha: 0.4),
                              ),
                            ),
                            showCheckmark: false,
                            onSelected: (_) {
                              setState(() => _selectedCategory = cat);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      'Showing ${filteredTools.length} of ${ToolsCatalog.allTools.length} modules'
                      '${_tierFilter == 'All' ? '' : ' · $_tierFilter'}'
                      '${_selectedCategory == 'All' ? '' : ' · $_selectedCategory'}'
                      '${_tierFilter == 'Pro' && !isPremium ? ' · tap any Pro module to upgrade' : ''}',
                      key: ValueKey(
                        '$_tierFilter-$_selectedCategory-${filteredTools.length}',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.55,
                        ),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Small Grid Tiles View
            Expanded(
              child: filteredTools.isEmpty
                  ? Center(
                      child: FadeSlideIn(
                        duration: const Duration(milliseconds: 280),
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
                                Icons.search_off,
                                size: 40,
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'No modules matching "$_searchQuery"'
                                  : 'No modules in this filter',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.75,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Reset search & filters'),
                              onPressed: _resetFilters,
                            ),
                          ],
                        ),
                      ),
                    )
                  : Scrollbar(
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        primary: false,
                        padding: const EdgeInsets.all(24.0),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1200),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 150,
                                    mainAxisExtent: 124,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                              itemCount: filteredTools.length,
                              itemBuilder: (context, index) {
                                final tool = filteredTools[index];
                                final stagger = (index % 12) * 28;
                                return FadeSlideIn(
                                  key: ValueKey(
                                    '${_tierFilter}_${_selectedCategory}_${_searchQuery}_${tool.id}',
                                  ),
                                  delay: Duration(milliseconds: stagger),
                                  duration: const Duration(milliseconds: 280),
                                  scaleFrom: true,
                                  child: SmallToolTile(
                                    tool: tool,
                                    onNavigateTab: widget.onNavigateTab,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
