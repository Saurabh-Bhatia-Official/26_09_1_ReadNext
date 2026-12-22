import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/readnext_modules.dart';
import '../../../state/shell_nav_provider.dart';
import '../../screens/analytics_screen.dart';
import '../../screens/attachments_share_screen.dart';
import '../../screens/cloud_backup_screen.dart';
import '../../screens/collaboration_screen.dart';
import '../../screens/customization_screen.dart';
import '../../screens/enterprise_tools_screen.dart';
import '../../screens/export_history_screen.dart';
import '../../screens/global_search_screen.dart';
import '../../screens/library_screen.dart';
import '../../screens/offline_mode_screen.dart';
import '../dialogs/premium_upgrade_dialog.dart';
import 'advanced_editor_view.dart';
import 'advanced_layout_tool_view.dart';
import 'batch_tool_view.dart';
import 'compare_tool_view.dart';
import 'compress_tool_view.dart';
import 'converter_tool_view.dart';
import 'digital_signature_view.dart';
import 'extract_tool_view.dart';
import 'forms_tool_view.dart';
import 'header_footer_tool_view.dart';
import 'merge_tool_view.dart';
import 'ocr_tool_view.dart';
import 'page_manager_view.dart';
import 'redact_tool_view.dart';
import 'repair_tool_view.dart';
import 'rotate_tool_view.dart';
import 'security_tool_view.dart';
import 'split_tool_view.dart';
import 'watermark_tool_view.dart';

typedef ToolOpenCallback =
    void Function(
      BuildContext context, {
      void Function(int tabIndex)? onNavigateTab,
    });

class ToolItem {
  final int number;
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String category;
  final bool isPro;
  final ToolOpenCallback onOpen;

  const ToolItem({
    required this.number,
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.category,
    required this.isPro,
    required this.onOpen,
  });

  /// Two-digit checklist number (01–50).
  String get code => number.toString().padLeft(2, '0');

  String get tierLabel => isPro ? 'PRO' : 'FREE';

  String get codeLabel => '$code · $tierLabel';

  ReadNextModule? get module => ReadNextCatalog.byId(id);

  String get searchText =>
      '$code $title $description $category $tierLabel '
              '${isPro ? 'pro paid premium' : 'free'}'
          .toLowerCase();
}

void _navigateTo(
  BuildContext context,
  void Function(int tabIndex)? onNavigateTab,
  int tab,
) {
  if (onNavigateTab != null) {
    onNavigateTab(tab);
    return;
  }
  // Fallback when opened from a context without an explicit callback
  // (e.g. the quick tools dialog): drive the shell navigation directly.
  try {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(shellNavProvider.notifier).select(tab);
  } catch (_) {
    // No shell available (standalone widget/test) — nothing to navigate to.
  }
}

void _push(BuildContext context, WidgetBuilder builder) {
  Navigator.of(context).push(MaterialPageRoute(builder: builder));
}

ToolOpenCallback _openFor(String id) {
  switch (id) {
    // ── 01–07 Workspace ────────────────────────────────────────────────
    case 'dashboard':
      return (c, {onNavigateTab}) => _navigateTo(c, onNavigateTab, 0);
    case 'recent':
      return (c, {onNavigateTab}) => _navigateTo(c, onNavigateTab, 4);
    case 'library':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const LibraryScreen(section: LibrarySection.library));
    case 'favorites':
      return (c, {onNavigateTab}) => _push(
        c,
        (_) => const LibraryScreen(section: LibrarySection.favorites),
      );
    case 'global_search':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const GlobalSearchScreen());
    case 'tags':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const LibraryScreen(section: LibrarySection.tags));
    case 'trash':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const LibraryScreen(section: LibrarySection.trash));

    // ── 08–19 Viewer & Annotate (all live in the Viewer tab) ───────────
    case 'reader_single':
    case 'reader_continuous':
    case 'book_view':
    case 'fullscreen_night':
    case 'bookmarks':
    case 'toc':
    case 'text_search':
    case 'text_select_copy':
    case 'highlights':
    case 'notes_comments':
    case 'draw_shapes':
    case 'stamps':
      return (c, {onNavigateTab}) => _navigateTo(c, onNavigateTab, 2);

    // ── 20–27 Organize & Page tools ────────────────────────────────────
    case 'merge':
      return (c, {onNavigateTab}) => _push(c, (_) => const MergeToolView());
    case 'split':
      return (c, {onNavigateTab}) => _push(c, (_) => const SplitToolView());
    case 'compress':
      return (c, {onNavigateTab}) => _push(c, (_) => const CompressToolView());
    case 'rotate':
      return (c, {onNavigateTab}) => _push(c, (_) => const RotateToolView());
    case 'extract':
      return (c, {onNavigateTab}) => _push(c, (_) => const ExtractToolView());
    case 'page_manager':
      return (c, {onNavigateTab}) => _push(c, (_) => const PageManagerView());
    case 'watermark':
      return (c, {onNavigateTab}) => _push(c, (_) => const WatermarkToolView());
    case 'header_footer':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const HeaderFooterToolView());

    // ── 28–31 Convert & Security (free) ────────────────────────────────
    case 'images_to_pdf':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const ConverterToolView(initialTabIndex: 1));
    case 'pdf_to_images':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const ConverterToolView(initialTabIndex: 0));
    case 'password_protect':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const SecurityToolView(initialTab: 0));
    case 'permissions':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const SecurityToolView(initialTab: 1));

    // ── 32–35 Workspace utility ────────────────────────────────────────
    case 'offline_mode':
      return (c, {onNavigateTab}) => _push(c, (_) => const OfflineModeScreen());
    case 'attachments_share':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const AttachmentsShareScreen());
    case 'settings':
      return (c, {onNavigateTab}) => _navigateTo(c, onNavigateTab, 5);
    case 'export_history':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const ExportHistoryScreen());

    // ── 36–50 Pro Suite ────────────────────────────────────────────────
    case 'advanced_editor':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const AdvancedEditorView());
    case 'digital_signature':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const DigitalSignatureView());
    case 'smart_ocr':
      return (c, {onNavigateTab}) => _push(c, (_) => const OcrToolView());
    case 'pdf_to_office':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const ConverterToolView(initialTabIndex: 2));
    case 'compare':
      return (c, {onNavigateTab}) => _push(c, (_) => const CompareToolView());
    case 'repair':
      return (c, {onNavigateTab}) => _push(c, (_) => const RepairToolView());
    case 'batch':
      return (c, {onNavigateTab}) => _push(c, (_) => const BatchToolView());
    case 'forms':
      return (c, {onNavigateTab}) => _push(c, (_) => const FormsToolView());
    case 'redact':
      return (c, {onNavigateTab}) => _push(c, (_) => const RedactToolView());
    case 'advanced_layout':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const AdvancedLayoutToolView());
    case 'cloud_backup':
      return (c, {onNavigateTab}) => _push(c, (_) => const CloudBackupScreen());
    case 'collaboration':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const CollaborationScreen());
    case 'analytics':
      return (c, {onNavigateTab}) => _push(c, (_) => const AnalyticsScreen());
    case 'customization':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const CustomizationScreen());
    case 'enterprise':
      return (c, {onNavigateTab}) =>
          _push(c, (_) => const EnterpriseToolsScreen());
    default:
      return (c, {onNavigateTab}) => _navigateTo(c, onNavigateTab, 1);
  }
}

class ToolsCatalog {
  /// Categories matching the 50-module checklist (first entry is "All").
  static const List<String> categories = ReadNextCatalog.categories;

  /// All 50 checklist modules (35 Free + 15 Pro), in checklist order.
  static final List<ToolItem> allTools = List<ToolItem>.unmodifiable(
    ReadNextCatalog.all.map(
      (m) => ToolItem(
        number: m.number,
        id: m.id,
        title: m.title,
        description: m.description,
        icon: m.icon,
        color: m.color,
        category: m.category,
        isPro: m.isPro,
        onOpen: _openFor(m.id),
      ),
    ),
  );

  static List<ToolItem> get freeTools =>
      allTools.where((t) => !t.isPro).toList(growable: false);

  static List<ToolItem> get proTools =>
      allTools.where((t) => t.isPro).toList(growable: false);

  static ToolItem? byId(String id) {
    for (final tool in allTools) {
      if (tool.id == id) return tool;
    }
    return null;
  }

  static ToolItem? byNumber(int number) {
    if (number < 1 || number > allTools.length) return null;
    return allTools[number - 1];
  }

  /// Opens [tool], showing the Pro upgrade dialog first when the user is on
  /// the Free plan and the module is a Pro module (36–50).
  static Future<void> openTool(
    BuildContext context,
    WidgetRef ref,
    ToolItem tool, {
    void Function(int tabIndex)? onNavigateTab,
    VoidCallback? beforeOpen,
  }) async {
    if (tool.isPro) {
      final granted = await ensureProAccess(
        context,
        ref,
        module: ReadNextCatalog.byId(tool.id),
      );
      if (!granted) return;
    }
    if (!context.mounted) return;

    // When the opener closes its own route before opening the tool (for
    // example the Quick Tools dialog), switch to the navigator overlay's
    // context, which stays mounted after the pop.
    var openContext = context;
    if (beforeOpen != null) {
      final navigator = Navigator.of(context);
      beforeOpen();
      final overlayContext = navigator.overlay?.context;
      if (overlayContext != null) {
        if (!overlayContext.mounted) return;
        openContext = overlayContext;
      } else if (!context.mounted) {
        return;
      }
    }
    tool.onOpen(openContext, onNavigateTab: onNavigateTab);
  }
}
