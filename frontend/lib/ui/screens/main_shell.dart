import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/shortcuts/app_shortcuts.dart';
import '../../../services/file_service.dart';
import '../../../state/auth_provider.dart';
import '../../../state/backend_providers.dart';
import '../../../state/document_provider.dart';
import '../../../state/license_provider.dart';
import '../../../state/queue_provider.dart';
import '../../../state/settings_provider.dart';
import '../../../state/shell_nav_provider.dart';
import '../widgets/dialogs/premium_upgrade_dialog.dart';
import '../widgets/tools/tool_common.dart';
import 'global_search_screen.dart';
import 'home_dashboard_screen.dart';
import 'processing_queue_screen.dart';
import 'recent_files_screen.dart';
import 'settings_screen.dart';
import 'tools_hub_screen.dart';
import 'viewer_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  void _navigateToTab(int index) {
    ref.read(shellNavProvider.notifier).select(index);
  }

  @override
  Widget build(BuildContext context) {
    final docState = ref.watch(documentProvider);
    final queue = ref.watch(queueProvider);
    final settingsState = ref.watch(settingsProvider);
    final currentIndex = ref.watch(shellNavProvider);
    final auth = ref.watch(authProvider);
    final license = ref.watch(licenseProvider);
    final theme = Theme.of(context);

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final isFullscreenReader =
        settingsState.isFullscreen && currentIndex == 2;
    final syncSvc = ref.watch(syncServiceProvider);

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyB):
            const ToggleLeftPanelIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          ToggleLeftPanelIntent: CallbackAction<ToggleLeftPanelIntent>(
            onInvoke: (_) {
              ref.read(settingsProvider.notifier).toggleLeftPanel();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            bottomNavigationBar: isMobile && !isFullscreenReader
                ? NavigationBar(
                    selectedIndex: currentIndex,
                    onDestinationSelected: (val) =>
                        ref.read(shellNavProvider.notifier).select(val),
                    height: 62,
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysShow,
                    destinations: [
                      const NavigationDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home),
                        label: 'Home',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.grid_view_outlined),
                        selectedIcon: Icon(Icons.grid_view),
                        label: 'Tools',
                      ),
                      NavigationDestination(
                        icon: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const Icon(Icons.menu_book_outlined),
                            if (docState.hasDocument)
                              Positioned(
                                top: -2,
                                right: -2,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        selectedIcon: const Icon(Icons.menu_book),
                        label: 'Viewer',
                      ),
                      NavigationDestination(
                        icon: Badge(
                          isLabelVisible: queue.activeCount > 0,
                          label: Text('${queue.activeCount}'),
                          child: const Icon(Icons.queue_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: queue.activeCount > 0,
                          label: Text('${queue.activeCount}'),
                          child: const Icon(Icons.queue),
                        ),
                        label: 'Queue',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.history_outlined),
                        selectedIcon: Icon(Icons.history),
                        label: 'Recent',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings),
                        label: 'Settings',
                      ),
                    ],
                  )
                : null,
            body: Column(
              children: [
                // Top Header Bar (hidden in fullscreen reader)
                if (!isFullscreenReader)
                  Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.appBarTheme.backgroundColor ??
                            theme.colorScheme.surface,
                        Color.lerp(
                          theme.appBarTheme.backgroundColor ??
                              theme.colorScheme.surface,
                          theme.colorScheme.primary,
                          0.07,
                        )!,
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    border: Border(
                      bottom: BorderSide(color: theme.dividerColor, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      // Left Panel Toggle (on desktop) & App Brand
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isMobile) ...[
                            IconButton(
                              icon: Icon(
                                settingsState.isLeftPanelOpen
                                    ? Icons.menu_open
                                    : Icons.menu,
                                size: 22,
                                color: theme.colorScheme.onSurface,
                              ),
                              tooltip: settingsState.isLeftPanelOpen
                                  ? 'Hide Left Panel (Ctrl+B)'
                                  : 'Show Left Panel (Ctrl+B)',
                              onPressed: () => ref
                                  .read(settingsProvider.notifier)
                                  .toggleLeftPanel(),
                            ),
                            const SizedBox(width: 4),
                          ],
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () =>
                                ref.read(shellNavProvider.notifier).select(0),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    padding: const EdgeInsets.all(1.5),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          theme.colorScheme.primary,
                                          const Color(0xFF06B6D4),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: [
                                        BoxShadow(
                                          color: theme.colorScheme.primary
                                              .withValues(alpha: 0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(
                                          6.5,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Image.asset(
                                        AppConstants.appLogoIcon,
                                        width: 27,
                                        height: 27,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ShaderMask(
                                    blendMode: BlendMode.srcIn,
                                    shaderCallback: (bounds) => LinearGradient(
                                      colors: [
                                        theme.colorScheme.onSurface,
                                        Color.lerp(
                                          theme.colorScheme.onSurface,
                                          theme.colorScheme.primary,
                                          0.55,
                                        )!,
                                      ],
                                    ).createShader(bounds),
                                    child: Text(
                                      AppConstants.appName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Active Document Title
                      if (docState.hasDocument) ...[
                        const SizedBox(width: 8),
                        Container(
                          height: 20,
                          width: 1,
                          color: theme.dividerColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.description,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  docState.metadata.title.isNotEmpty
                                      ? docState.metadata.title
                                      : 'Document.pdf',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (!isMobile) ...[
                                const SizedBox(width: 6),
                                Text(
                                  '(${docState.metadata.pageCount} p.)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ] else ...[
                        const Spacer(),
                      ],

                      // Notification Toast / Banner in top bar
                      if (queue.lastNotification != null && !isMobile)
                        InkWell(
                          onTap: () => ref
                              .read(queueProvider.notifier)
                              .clearNotification(),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: queue.isErrorNotification
                                  ? Colors.red.withValues(alpha: 0.15)
                                  : Colors.green.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: queue.isErrorNotification
                                    ? Colors.red
                                    : Colors.green,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  queue.isErrorNotification
                                      ? Icons.error_outline
                                      : Icons.check_circle_outline,
                                  color: queue.isErrorNotification
                                      ? Colors.red
                                      : Colors.green,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  queue.lastNotification!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: queue.isErrorNotification
                                        ? Colors.red.shade900
                                        : Colors.green.shade900,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.close, size: 14),
                              ],
                            ),
                          ),
                        ),

                      // Offline / Sync status chip (desktop)
                      if (!isMobile && !docState.hasDocument)
                        ListenableBuilder(
                          listenable: syncSvc,
                          builder: (context, _) {
                            final s = syncSvc.status;
                            final label = s.isSyncing
                                ? 'Syncing…'
                                : s.isOnline
                                ? (s.pendingCount > 0
                                      ? 'Online · ${s.pendingCount} pending'
                                      : 'Online · Synced')
                                : 'Offline ready';
                            final chipColor = s.isOnline
                                ? const Color(0xFF10B981)
                                : const Color(0xFFF59E0B);
                            return Tooltip(
                              message: s.lastError ?? 'Tap to sync now',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => syncSvc.syncNow(),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: chipColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: chipColor.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        s.isOnline
                                            ? Icons.cloud_done_outlined
                                            : Icons.offline_bolt_outlined,
                                        size: 13,
                                        color:
                                            theme.brightness == Brightness.dark
                                            ? const Color(0xFF6EE7B7)
                                            : const Color(0xFF047857),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              theme.brightness ==
                                                  Brightness.dark
                                              ? const Color(0xFF6EE7B7)
                                              : const Color(0xFF047857),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                      // Global Search Quick Action
                      IconButton(
                        icon: const Icon(Icons.search_rounded, size: 20),
                        tooltip: 'Global Search',
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const GlobalSearchScreen(),
                            ),
                          );
                        },
                      ),

                      // Open File Quick Action
                      IconButton(
                        icon: const Icon(Icons.file_open_outlined, size: 20),
                        tooltip: 'Open PDF Document',
                        onPressed: () async {
                          final picked =
                              await FileService.pickPdfFileWithData();
                          if (picked != null && context.mounted) {
                            await openPdfInViewer(
                              context,
                              ref,
                              picked: picked,
                            );
                          }
                        },
                      ),

                      // Account / plan menu
                      PopupMenuButton<String>(
                        tooltip: 'Account & plan',
                        padding: EdgeInsets.zero,
                        onSelected: (value) async {
                          if (value == 'upgrade') {
                            await PremiumUpgradeDialog.show(context);
                          } else if (value == 'logout') {
                            await ref.read(authProvider.notifier).logout();
                            ref.read(shellNavProvider.notifier).select(0);
                          }
                        },
                        itemBuilder: (menuContext) => [
                          PopupMenuItem<String>(
                            enabled: false,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  auth.user?.displayName ?? 'Guest',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${auth.user?.roleLabel ?? 'Local account'} · '
                                  '${license.isPremium ? license.planLabel : 'Free'} plan',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          if (!license.isPremium)
                            const PopupMenuItem<String>(
                              value: 'upgrade',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: Icon(
                                  Icons.workspace_premium_rounded,
                                  color: Color(0xFFF59E0B),
                                  size: 20,
                                ),
                                title: Text('Upgrade to Pro'),
                              ),
                            ),
                          const PopupMenuItem<String>(
                            value: 'logout',
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              leading: Icon(Icons.logout_rounded, size: 20),
                              title: Text('Log out'),
                            ),
                          ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(1.6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: license.isPremium
                                        ? const [
                                            Color(0xFFF59E0B),
                                            Color(0xFFEA580C),
                                          ]
                                        : [
                                            theme.colorScheme.primary,
                                            const Color(0xFF06B6D4),
                                          ],
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 12.5,
                                  backgroundColor: theme.cardColor,
                                  child: Text(
                                    auth.user?.initials ?? '?',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: license.isPremium
                                          ? const Color(0xFFD97706)
                                          : theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                              if (!isMobile) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (license.isPremium
                                            ? const Color(0xFFF59E0B)
                                            : theme.colorScheme.onSurface)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    license.isPremium ? 'PRO' : 'FREE',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                      color: license.isPremium
                                          ? const Color(0xFFD97706)
                                          : theme.colorScheme.onSurface
                                                .withValues(alpha: 0.7),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Body (Navigation Rail on Desktop + Screens)
                Expanded(
                  child: Row(
                    children: [
                      if (!isMobile &&
                          settingsState.isLeftPanelOpen &&
                          !isFullscreenReader) ...[
                        LayoutBuilder(
                          builder: (context, constraint) {
                            return SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraint.maxHeight,
                                ),
                                child: IntrinsicHeight(
                                  child: NavigationRail(
                                    selectedIndex: currentIndex,
                                    onDestinationSelected: (val) => ref
                                        .read(shellNavProvider.notifier)
                                        .select(val),
                                    labelType: NavigationRailLabelType.all,
                                    leading: const SizedBox(height: 8),
                                    destinations: [
                                      const NavigationRailDestination(
                                        icon: Icon(Icons.home_outlined),
                                        selectedIcon: Icon(Icons.home),
                                        label: Text('Home'),
                                      ),
                                      const NavigationRailDestination(
                                        icon: Icon(Icons.grid_view_outlined),
                                        selectedIcon: Icon(Icons.grid_view),
                                        label: Text('Tools'),
                                      ),
                                      NavigationRailDestination(
                                        icon: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            const Icon(
                                              Icons.menu_book_outlined,
                                            ),
                                            if (docState.hasDocument)
                                              Positioned(
                                                top: -2,
                                                right: -2,
                                                child: Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: Colors.green,
                                                        shape: BoxShape.circle,
                                                      ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        selectedIcon: const Icon(
                                          Icons.menu_book,
                                        ),
                                        label: const Text('Viewer'),
                                      ),
                                      NavigationRailDestination(
                                        icon: Badge(
                                          isLabelVisible: queue.activeCount > 0,
                                          label: Text('${queue.activeCount}'),
                                          child: const Icon(
                                            Icons.queue_outlined,
                                          ),
                                        ),
                                        selectedIcon: Badge(
                                          isLabelVisible: queue.activeCount > 0,
                                          label: Text('${queue.activeCount}'),
                                          child: const Icon(Icons.queue),
                                        ),
                                        label: const Text('Queue'),
                                      ),
                                      const NavigationRailDestination(
                                        icon: Icon(Icons.history_outlined),
                                        selectedIcon: Icon(Icons.history),
                                        label: Text('Recent'),
                                      ),
                                      const NavigationRailDestination(
                                        icon: Icon(Icons.settings_outlined),
                                        selectedIcon: Icon(Icons.settings),
                                        label: Text('Settings'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const VerticalDivider(thickness: 1, width: 1),
                      ],

                      // Active Tab Screen
                      Expanded(
                        child: IndexedStack(
                          index: currentIndex,
                          children: [
                            HomeDashboardScreen(onNavigateTab: _navigateToTab),
                            ToolsHubScreen(onNavigateTab: _navigateToTab),
                            const ViewerScreen(),
                            const ProcessingQueueScreen(),
                            RecentFilesScreen(onNavigateTab: _navigateToTab),
                            const SettingsScreen(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
