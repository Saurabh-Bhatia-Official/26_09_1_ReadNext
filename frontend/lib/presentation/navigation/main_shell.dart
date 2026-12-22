import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/module_catalog.dart';
import '../../core/widgets/readnext_logo.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../data/models/app_models.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/pdf_reader/pdf_reader_screen.dart';
import '../../features/pdf_tools/pdf_tools_screen.dart';
import '../../features/pro/pro_suite_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../providers/app_providers.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _tabIndex =
      0; // 0: Dashboard, 1: Library, 2: PDF Tools, 3: Pro Suite, 4: All 50 Modules, 5: Settings
  PdfToolKind _activeFreeTool = PdfToolKind.merge;
  ProModuleKind _activeProModule = ProModuleKind.editor;
  LibraryViewFilter _libraryFilter = LibraryViewFilter.all;

  void _openDocument(DocumentModel doc) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => PdfReaderScreen(document: doc)));
  }

  Future<void> _importPdfGlobal() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open PDF picker: $error')),
        );
      }
      return;
    }
    if (files.isEmpty) return;
    final imported = <String>[];
    final failures = <String>[];
    for (final picked in files) {
      try {
        final bytes = await picked.readAsBytes();
        final inspected = await ref.read(pdfEngineProvider).inspectPdf(bytes);
        final doc = await ref
            .read(libraryRepoProvider)
            .importPdfBytes(
              userId: user.id,
              fileName: picked.name,
              bytes: bytes,
              pageCount: inspected.pageCount,
              extractedText: inspected.extractedText,
              isEncrypted: inspected.isEncrypted,
              hasPassword: inspected.isEncrypted,
            );
        imported.add(doc.title);
      } catch (e) {
        failures.add('${picked.name}: $e');
      }
    }
    await ref.read(libraryProvider.notifier).reload();
    if (mounted && (imported.isNotEmpty || failures.isNotEmpty)) {
      final message = [
        if (imported.isNotEmpty)
          'Imported ${imported.length} PDF${imported.length == 1 ? '' : 's'}.',
        if (failures.isNotEmpty) 'Failed: ${failures.join('; ')}',
      ].join(' ');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _openModule(ReadNextModule module) {
    if (module.isPro) {
      final proKind = switch (module.number) {
        36 => ProModuleKind.editor,
        37 => ProModuleKind.signature,
        38 => ProModuleKind.ocr,
        39 => ProModuleKind.officeConvert,
        40 => ProModuleKind.compare,
        41 => ProModuleKind.repair,
        42 => ProModuleKind.batch,
        43 => ProModuleKind.forms,
        44 => ProModuleKind.redact,
        45 => ProModuleKind.advConvert,
        46 => ProModuleKind.cloudWorkspace,
        47 => ProModuleKind.collaboration,
        48 => ProModuleKind.analytics,
        49 => ProModuleKind.customization,
        _ => ProModuleKind.enterprise,
      };
      setState(() {
        _activeProModule = proKind;
        _tabIndex = 3;
      });
      return;
    }

    if (module.number >= 20 && module.number <= 31 || module.number == 35) {
      final toolKind = switch (module.number) {
        20 => PdfToolKind.merge,
        21 => PdfToolKind.split,
        22 => PdfToolKind.compress,
        23 => PdfToolKind.rotate,
        24 => PdfToolKind.extract,
        25 => PdfToolKind.reorderDelete,
        26 => PdfToolKind.watermark,
        27 => PdfToolKind.headerFooter,
        28 => PdfToolKind.imagesToPdf,
        29 => PdfToolKind.pdfToImages,
        30 => PdfToolKind.passwordProtect,
        31 => PdfToolKind.permissions,
        _ => PdfToolKind.history,
      };
      setState(() {
        _activeFreeTool = toolKind;
        _tabIndex = 2;
      });
      return;
    }

    if (module.number == 1) {
      setState(() => _tabIndex = 0);
    } else if (module.number == 2) {
      setState(() {
        _libraryFilter = LibraryViewFilter.recent;
        _tabIndex = 1;
      });
    } else if (module.number == 4) {
      setState(() {
        _libraryFilter = LibraryViewFilter.favorites;
        _tabIndex = 1;
      });
    } else if (module.number == 7) {
      setState(() {
        _libraryFilter = LibraryViewFilter.trash;
        _tabIndex = 1;
      });
    } else if (module.number == 32 || module.number == 34) {
      setState(() => _tabIndex = 5);
    } else if (module.number >= 8 && module.number <= 19) {
      final docs = ref.read(libraryProvider).documents;
      if (docs.isNotEmpty) {
        _openDocument(docs.first);
      } else {
        setState(() => _tabIndex = 1);
      }
    } else {
      setState(() {
        _libraryFilter = LibraryViewFilter.all;
        _tabIndex = 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final syncSvc = ref.watch(syncServiceProvider);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final pages = [
      DashboardScreen(
        onImportPdf: _importPdfGlobal,
        onOpenDocument: _openDocument,
        onNavigateTab: (i) => setState(() => _tabIndex = i),
        onOpenModule: _openModule,
      ),
      LibraryScreen(
        key: ValueKey('lib_${_libraryFilter.name}'),
        onOpenDocument: _openDocument,
        initialFilter: _libraryFilter,
      ),
      PdfToolsScreen(
        initialTool: _activeFreeTool,
        onOpenDocument: _openDocument,
      ),
      ProSuiteScreen(
        initialModule: _activeProModule,
        onGoToSettings: () => setState(() => _tabIndex = 5),
      ),
      _AllModulesDirectory(isPro: auth.isPro, onOpenModule: _openModule),
      const SettingsScreen(),
    ];

    const navItems = [
      (
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard_rounded,
      ),
      (
        label: 'Library',
        icon: Icons.folder_outlined,
        activeIcon: Icons.folder_rounded,
      ),
      (
        label: 'PDF Tools',
        icon: Icons.handyman_outlined,
        activeIcon: Icons.handyman_rounded,
      ),
      (
        label: 'Pro Suite',
        icon: Icons.workspace_premium_outlined,
        activeIcon: Icons.workspace_premium_rounded,
      ),
      (
        label: '50 Modules',
        icon: Icons.apps_outlined,
        activeIcon: Icons.apps_rounded,
      ),
      (
        label: 'Settings',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isMobile = ResponsiveBreakpoints.isMobile(w);
        final isDesktop = ResponsiveBreakpoints.isDesktop(w);

        return Scaffold(
          appBar: isDesktop
              ? null
              : AppBar(
                  title: const ReadNextLogo(height: 30, borderRadius: 6),
                  actions: [
                    ListenableBuilder(
                      listenable: syncSvc,
                      builder: (_, _) => IconButton(
                        tooltip: syncSvc.status.isOnline
                            ? 'Sync Now'
                            : 'Offline Mode',
                        onPressed: () => syncSvc.syncNow(),
                        icon: Icon(
                          syncSvc.status.isOnline
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_off_outlined,
                          color: syncSvc.status.isOnline
                              ? Colors.green
                              : Colors.orange,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Center(
                        child: auth.isPro
                            ? const ProBadge(compact: true)
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
          body: Row(
            children: [
              if (isDesktop)
                _DesktopSidebar(
                  selectedIndex: _tabIndex,
                  isPro: auth.isPro,
                  username: user.displayName,
                  syncSvc: syncSvc,
                  items: navItems,
                  onSelect: (i) => setState(() => _tabIndex = i),
                )
              else if (!isMobile)
                NavigationRail(
                  selectedIndex: _tabIndex,
                  onDestinationSelected: (i) => setState(() => _tabIndex = i),
                  labelType: NavigationRailLabelType.all,
                  leading: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: ReadNextLogo(height: 28, borderRadius: 6),
                  ),
                  destinations: navItems
                      .map(
                        (item) => NavigationRailDestination(
                          icon: Icon(item.icon),
                          selectedIcon: Icon(item.activeIcon),
                          label: Text(item.label),
                        ),
                      )
                      .toList(),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: ref.watch(appearanceProvider).reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: KeyedSubtree(
                    key: ValueKey(_tabIndex),
                    child: pages[_tabIndex],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: isMobile
              ? NavigationBar(
                  selectedIndex: _tabIndex > 4 ? 4 : _tabIndex,
                  onDestinationSelected: (i) => setState(() => _tabIndex = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.folder_outlined),
                      label: 'Library',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.handyman_outlined),
                      label: 'Tools',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.workspace_premium_outlined),
                      label: 'Pro',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.apps_outlined),
                      label: 'More',
                    ),
                  ],
                )
              : null,
          drawer: isMobile
              ? Drawer(
                  child: SafeArea(
                    child: ListView(
                      children: [
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: ReadNextLogo(height: 36),
                        ),
                        const Divider(),
                        ...List.generate(navItems.length, (i) {
                          final item = navItems[i];
                          return ListTile(
                            selected: _tabIndex == i,
                            leading: Icon(
                              _tabIndex == i ? item.activeIcon : item.icon,
                            ),
                            title: Text(item.label),
                            onTap: () {
                              Navigator.pop(context);
                              setState(() => _tabIndex = i);
                            },
                          );
                        }),
                      ],
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.selectedIndex,
    required this.isPro,
    required this.username,
    required this.syncSvc,
    required this.items,
    required this.onSelect,
  });

  final int selectedIndex;
  final bool isPro;
  final String username;
  final dynamic syncSvc;
  final List<({String label, IconData icon, IconData activeIcon})> items;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 245,
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(
          right: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: ReadNextLogo(height: 40),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final item = items[i];
                final selected = selectedIndex == i;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    selected: selected,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    selectedTileColor: cs.primaryContainer.withValues(
                      alpha: 0.55,
                    ),
                    leading: Icon(
                      selected ? item.activeIcon : item.icon,
                      size: 20,
                    ),
                    title: Text(
                      item.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    trailing: i == 3 ? const ProBadge(compact: true) : null,
                    onTap: () => onSelect(i),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          ListenableBuilder(
            listenable: syncSvc,
            builder: (_, _) {
              final st = syncSvc.status;
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            username,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isPro)
                          const ProBadge(compact: true)
                        else
                          const Text(
                            'FREE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () => syncSvc.syncNow(),
                      child: Row(
                        children: [
                          Icon(
                            st.isOnline
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_off_outlined,
                            size: 16,
                            color: st.isOnline ? Colors.green : Colors.orange,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              st.isSyncing
                                  ? 'Syncing...'
                                  : '${st.isOnline ? 'Online' : 'Offline'} • ${st.pendingCount} pending',
                              style: Theme.of(context).textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AllModulesDirectory extends StatelessWidget {
  const _AllModulesDirectory({required this.isPro, required this.onOpenModule});

  final bool isPro;
  final void Function(ReadNextModule) onOpenModule;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cols = ResponsiveBreakpoints.gridColumns(width, minItemWidth: 260);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: MaxWidthContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'All 50 ReadNext Modules',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '35 Free Modules + 15 Pro Modules (${isPro ? 'All 50 Unlocked' : 'Pro Upgrade Available in Settings'})',
            ),
            const SizedBox(height: 18),
            ...ModuleCategory.values.map((cat) {
              final items = ModuleCatalog.allModules
                  .where((m) => m.category == cat)
                  .toList();
              return Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cat.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        mainAxisExtent: 98,
                      ),
                      itemBuilder: (_, i) {
                        final m = items[i];
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => onOpenModule(m),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Icon(
                                    m.icon,
                                    size: 22,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${m.number.toString().padLeft(2, '0')}. ${m.title}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13.5,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (m.isPro)
                                              const ProBadge(compact: true),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          m.subtitle,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
