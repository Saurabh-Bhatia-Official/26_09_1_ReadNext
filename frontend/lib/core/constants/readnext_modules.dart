import 'package:material_ui/material_ui.dart';

/// A single module from the official ReadNext 50-module checklist.
class ReadNextModule {
  final int number;
  final String id;
  final String title;
  final String description;
  final String category;
  final bool isPro;
  final IconData icon;
  final Color color;

  const ReadNextModule({
    required this.number,
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.isPro,
    required this.icon,
    required this.color,
  });

  /// Two-digit module code such as "01" or "42".
  String get code => number.toString().padLeft(2, '0');

  String get tierLabel => isPro ? 'PRO' : 'FREE';

  String get searchText =>
      '$code $title $description $category ${isPro ? 'pro paid premium' : 'free'}'
          .toLowerCase();
}

/// Subscription / pricing information shown on the login and upgrade screens.
class ReadNextPlan {
  final String id;
  final String name;
  final String price;
  final String period;
  final String note;
  final bool isPopular;

  const ReadNextPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.period,
    required this.note,
    this.isPopular = false,
  });
}

/// The complete 50-module catalogue (35 Free + 15 Pro) extracted from the
/// ReadNext Module Checklist.
class ReadNextCatalog {
  ReadNextCatalog._();

  static const List<String> categories = [
    'All',
    'Workspace',
    'Organize',
    'Viewer & Annotate',
    'Optimize',
    'Convert',
    'Edit & Security',
    'OCR (Text)',
    'Pro Suite',
  ];

  static const List<ReadNextPlan> plans = [
    ReadNextPlan(
      id: 'free',
      name: 'Free',
      price: '₹0',
      period: 'forever',
      note: '35 essential PDF modules',
    ),
    ReadNextPlan(
      id: 'monthly',
      name: 'Pro Monthly',
      price: '₹149',
      period: '/ month',
      note: 'All 50 modules · cancel anytime',
    ),
    ReadNextPlan(
      id: 'annual',
      name: 'Pro Annual',
      price: '₹999',
      period: '/ year',
      note: 'Best value · 44% savings',
      isPopular: true,
    ),
    ReadNextPlan(
      id: 'lifetime',
      name: 'Lifetime',
      price: '₹2,499',
      period: 'one-time',
      note: 'Pay once, own forever',
    ),
  ];

  static const List<ReadNextModule> all = [
    // ───────────────────────── FREE · WORKSPACE (01–07) ─────────────────────────
    ReadNextModule(
      number: 1,
      id: 'dashboard',
      title: 'Dashboard & Home',
      description:
          'Your command centre with quick actions, recent files and workspace insights.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.space_dashboard_outlined,
      color: Color(0xFF2563EB),
    ),
    ReadNextModule(
      number: 2,
      id: 'recent',
      title: 'Recent Documents',
      description:
          'Jump back into recently opened PDFs with reading progress and resume points.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.history,
      color: Color(0xFF0EA5E9),
    ),
    ReadNextModule(
      number: 3,
      id: 'library',
      title: 'My Library / Folders',
      description:
          'Organise documents into colour-coded folders and import PDFs into your library.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.folder_special_outlined,
      color: Color(0xFFF59E0B),
    ),
    ReadNextModule(
      number: 4,
      id: 'favorites',
      title: 'Favorites',
      description:
          'Star the documents you use most and find them instantly in one place.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.star_outline_rounded,
      color: Color(0xFFEAB308),
    ),
    ReadNextModule(
      number: 5,
      id: 'global_search',
      title: 'Global Search',
      description:
          'Search documents, tags, tools and activity history from a single command bar.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.manage_search_rounded,
      color: Color(0xFF6366F1),
    ),
    ReadNextModule(
      number: 6,
      id: 'tags',
      title: 'Tags & Categories',
      description:
          'Label documents with reusable tags and filter your library by category.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.sell_outlined,
      color: Color(0xFF14B8A6),
    ),
    ReadNextModule(
      number: 7,
      id: 'trash',
      title: 'Trash & Restore',
      description:
          'Deleted documents wait safely in Trash — restore them or remove them forever.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.delete_outline_rounded,
      color: Color(0xFFEF4444),
    ),

    // ─────────────────────── FREE · READER & ANNOTATE (08–19) ───────────────────────
    ReadNextModule(
      number: 8,
      id: 'reader_single',
      title: 'PDF Reader – Single Page',
      description:
          'Focused single-page reading with crisp rendering and instant page switching.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.crop_portrait_rounded,
      color: Color(0xFF3B82F6),
    ),
    ReadNextModule(
      number: 9,
      id: 'reader_continuous',
      title: 'PDF Reader – Continuous Scroll',
      description:
          'Seamless vertical scrolling through long documents with smooth performance.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.swap_vert_rounded,
      color: Color(0xFF3B82F6),
    ),
    ReadNextModule(
      number: 10,
      id: 'book_view',
      title: 'Book View & Zoom',
      description:
          'Two-page book layout with pinch, slider and preset zoom controls from 50% to 500%.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.auto_stories_outlined,
      color: Color(0xFF0D9488),
    ),
    ReadNextModule(
      number: 11,
      id: 'fullscreen_night',
      title: 'Fullscreen & Night Mode',
      description:
          'Distraction-free fullscreen reading with night mode and multiple themes.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.dark_mode_outlined,
      color: Color(0xFF475569),
    ),
    ReadNextModule(
      number: 12,
      id: 'bookmarks',
      title: 'Bookmarks',
      description:
          'Bookmark important pages with titles and jump back to them from the sidebar.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.bookmark_border_rounded,
      color: Color(0xFF8B5CF6),
    ),
    ReadNextModule(
      number: 13,
      id: 'toc',
      title: 'Table of Contents',
      description:
          'Navigate multi-level PDF outlines with one click from the navigation sidebar.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.format_list_bulleted_rounded,
      color: Color(0xFF6366F1),
    ),
    ReadNextModule(
      number: 14,
      id: 'text_search',
      title: 'Text Search in PDF',
      description:
          'Find any word or phrase across the document with match highlighting.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.find_in_page_outlined,
      color: Color(0xFF0284C7),
    ),
    ReadNextModule(
      number: 15,
      id: 'text_select_copy',
      title: 'Text Selection & Copy',
      description:
          'Select text on a page and copy it to the clipboard in one gesture.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.content_copy_rounded,
      color: Color(0xFF0EA5E9),
    ),
    ReadNextModule(
      number: 16,
      id: 'highlights',
      title: 'Highlights',
      description:
          'Highlight key passages in six vibrant colours that save with your document.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.highlight_alt_rounded,
      color: Color(0xFFF59E0B),
    ),
    ReadNextModule(
      number: 17,
      id: 'notes_comments',
      title: 'Notes & Comments',
      description:
          'Attach sticky notes and comments to any page to capture your thoughts.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.sticky_note_2_outlined,
      color: Color(0xFFF97316),
    ),
    ReadNextModule(
      number: 18,
      id: 'draw_shapes',
      title: 'Draw & Shapes',
      description:
          'Sketch freehand ink or add rectangles, circles, arrows and lines on top of pages.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.gesture_rounded,
      color: Color(0xFFEC4899),
    ),
    ReadNextModule(
      number: 19,
      id: 'stamps',
      title: 'Stamps',
      description:
          'Apply ready-made APPROVED, DRAFT, CONFIDENTIAL and other review stamps.',
      category: 'Viewer & Annotate',
      isPro: false,
      icon: Icons.approval_outlined,
      color: Color(0xFFDC2626),
    ),

    // ───────────────────────── FREE · ORGANIZE (20–25) ─────────────────────────
    ReadNextModule(
      number: 20,
      id: 'merge',
      title: 'Merge PDF',
      description:
          'Combine multiple PDFs in your preferred order, even choosing specific pages.',
      category: 'Organize',
      isPro: false,
      icon: Icons.call_merge_rounded,
      color: Color(0xFF1E88E5),
    ),
    ReadNextModule(
      number: 21,
      id: 'split',
      title: 'Split PDF',
      description:
          'Split every page, by ranges, equal groups, bookmarks or extract selected pages.',
      category: 'Organize',
      isPro: false,
      icon: Icons.call_split_rounded,
      color: Color(0xFF00897B),
    ),
    ReadNextModule(
      number: 22,
      id: 'compress',
      title: 'Compress PDF',
      description:
          'Shrink PDF size with Low, Medium, High or custom compression presets.',
      category: 'Optimize',
      isPro: false,
      icon: Icons.compress_rounded,
      color: Color(0xFF0D9488),
    ),
    ReadNextModule(
      number: 23,
      id: 'rotate',
      title: 'Rotate PDF',
      description:
          'Rotate all pages or a selected range permanently by 90°, 180° or 270°.',
      category: 'Organize',
      isPro: false,
      icon: Icons.rotate_right_rounded,
      color: Color(0xFF00ACC1),
    ),
    ReadNextModule(
      number: 24,
      id: 'extract',
      title: 'Extract Pages & Images',
      description:
          'Pull selected pages into a new PDF and export page images as PNG files.',
      category: 'Organize',
      isPro: false,
      icon: Icons.file_copy_outlined,
      color: Color(0xFF546E7A),
    ),
    ReadNextModule(
      number: 25,
      id: 'page_manager',
      title: 'Delete / Reorder Pages',
      description:
          'Visual thumbnail grid to drag-reorder, duplicate, rotate, reverse or delete pages.',
      category: 'Organize',
      isPro: false,
      icon: Icons.view_carousel_outlined,
      color: Color(0xFF3949AB),
    ),

    // ───────────────────────── FREE · EDIT & SECURITY (26–27, 30–31) ─────────────────────────
    ReadNextModule(
      number: 26,
      id: 'watermark',
      title: 'Watermark',
      description:
          'Apply text or logo watermarks with opacity, angle, position and page targeting.',
      category: 'Edit & Security',
      isPro: false,
      icon: Icons.branding_watermark_outlined,
      color: Color(0xFF7B1FA2),
    ),
    ReadNextModule(
      number: 27,
      id: 'header_footer',
      title: 'Page Numbers & Header Footer',
      description:
          'Add custom headers, footers and page numbers with six position options.',
      category: 'Edit & Security',
      isPro: false,
      icon: Icons.pin_outlined,
      color: Color(0xFF455A64),
    ),

    // ───────────────────────── FREE · CONVERT (28–29) ─────────────────────────
    ReadNextModule(
      number: 28,
      id: 'images_to_pdf',
      title: 'Images to PDF',
      description:
          'Combine JPG, PNG and WEBP images into a single PDF with page size presets.',
      category: 'Convert',
      isPro: false,
      icon: Icons.add_photo_alternate_outlined,
      color: Color(0xFF3F51B5),
    ),
    ReadNextModule(
      number: 29,
      id: 'pdf_to_images',
      title: 'PDF to Images',
      description:
          'Convert all or selected pages into high-resolution PNG, JPG or WEBP images.',
      category: 'Convert',
      isPro: false,
      icon: Icons.photo_library_outlined,
      color: Color(0xFF8E24AA),
    ),
    ReadNextModule(
      number: 30,
      id: 'password_protect',
      title: 'Password Protect',
      description:
          'Lock your PDF with a password and remove it again with authorised access.',
      category: 'Edit & Security',
      isPro: false,
      icon: Icons.lock_outline_rounded,
      color: Color(0xFFD32F2F),
    ),
    ReadNextModule(
      number: 31,
      id: 'permissions',
      title: 'Permissions & Encryption',
      description:
          'Control printing, copying, modifying and annotating with granular permissions.',
      category: 'Edit & Security',
      isPro: false,
      icon: Icons.enhanced_encryption_outlined,
      color: Color(0xFFB91C1C),
    ),
    ReadNextModule(
      number: 32,
      id: 'offline_mode',
      title: 'Offline Mode',
      description:
          'Keep working without internet — your documents stay on your device.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.offline_bolt_outlined,
      color: Color(0xFF059669),
    ),
    ReadNextModule(
      number: 33,
      id: 'attachments_share',
      title: 'File Attachments & Share',
      description:
          'Attach supporting files to documents and share them with a single click.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.attach_file_rounded,
      color: Color(0xFF0891B2),
    ),
    ReadNextModule(
      number: 34,
      id: 'settings',
      title: 'Settings & Security',
      description:
          'Personalise themes, accent colours, text size, reading defaults and privacy.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.settings_outlined,
      color: Color(0xFF64748B),
    ),
    ReadNextModule(
      number: 35,
      id: 'export_history',
      title: 'PDF Export & History',
      description:
          'Review every export and conversion with quick access to saved files.',
      category: 'Workspace',
      isPro: false,
      icon: Icons.history_toggle_off_rounded,
      color: Color(0xFF475569),
    ),

    // ───────────────────────── PRO · 15 MODULES (36–50) ─────────────────────────
    ReadNextModule(
      number: 36,
      id: 'advanced_editor',
      title: 'Advanced PDF Editor',
      description:
          'Overlay edited text blocks at precise positions with custom font sizes.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.edit_document,
      color: Color(0xFF7C3AED),
    ),
    ReadNextModule(
      number: 37,
      id: 'digital_signature',
      title: 'Digital Signature',
      description:
          'Draw a signature and stamp it with signer identity, reason and timestamp.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.draw_outlined,
      color: Color(0xFF2563EB),
    ),
    ReadNextModule(
      number: 38,
      id: 'smart_ocr',
      title: 'Smart OCR (English / Hindi / Marathi)',
      description:
          'Recognise text from scanned PDFs and images in English, Hindi and Marathi.',
      category: 'OCR (Text)',
      isPro: true,
      icon: Icons.document_scanner_outlined,
      color: Color(0xFFE64A19),
    ),
    ReadNextModule(
      number: 39,
      id: 'pdf_to_office',
      title: 'PDF to Word / Excel / PowerPoint',
      description:
          'Turn PDFs into editable DOCX, XLSX and PPTX files entirely offline.',
      category: 'Convert',
      isPro: true,
      icon: Icons.sync_alt_rounded,
      color: Color(0xFF1976D2),
    ),
    ReadNextModule(
      number: 40,
      id: 'compare',
      title: 'Compare PDFs',
      description:
          'Spot added, removed and changed text between two document versions.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.compare_arrows_rounded,
      color: Color(0xFF303F9F),
    ),
    ReadNextModule(
      number: 41,
      id: 'repair',
      title: 'Repair PDF',
      description:
          'Recover damaged or corrupted PDFs by rebuilding them page by page.',
      category: 'Optimize',
      isPro: true,
      icon: Icons.build_circle_outlined,
      color: Color(0xFFEA580C),
    ),
    ReadNextModule(
      number: 42,
      id: 'batch',
      title: 'Batch Process',
      description:
          'Queue multiple files for batch compress, convert, watermark, OCR and more.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.dynamic_feed_outlined,
      color: Color(0xFF00796B),
    ),
    ReadNextModule(
      number: 43,
      id: 'forms',
      title: 'Form Fill & Create Forms',
      description:
          'Build form fields, fill in values and flatten them into a polished PDF.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.fact_check_outlined,
      color: Color(0xFF0F766E),
    ),
    ReadNextModule(
      number: 44,
      id: 'redact',
      title: 'Redact & Secure Pro',
      description:
          'Permanently burn black redaction boxes into page pixels — nothing recoverable.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.visibility_off_outlined,
      color: Color(0xFF111827),
    ),
    ReadNextModule(
      number: 45,
      id: 'advanced_layout',
      title: 'Advanced Convert & Layout',
      description:
          'Re-layout documents on A4, Letter or Legal with custom margins and value stamps.',
      category: 'Convert',
      isPro: true,
      icon: Icons.aspect_ratio_rounded,
      color: Color(0xFF9333EA),
    ),
    ReadNextModule(
      number: 46,
      id: 'cloud_backup',
      title: 'Unlimited Workspace & Cloud Backup',
      description:
          'Back up your library, preferences and history to a portable file and restore anytime.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.cloud_upload_outlined,
      color: Color(0xFF0284C7),
    ),
    ReadNextModule(
      number: 47,
      id: 'collaboration',
      title: 'Collaboration & Sharing',
      description:
          'Collect reviewer comments per document and copy share-ready review summaries.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.groups_outlined,
      color: Color(0xFFDB2777),
    ),
    ReadNextModule(
      number: 48,
      id: 'analytics',
      title: 'Advanced Analytics & History',
      description:
          'Understand your workspace with usage statistics, charts and full activity history.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.insights_outlined,
      color: Color(0xFF4F46E5),
    ),
    ReadNextModule(
      number: 49,
      id: 'customization',
      title: 'Advanced Customization',
      description:
          'Fine-tune themes, accent colours, text scaling and workspace preferences.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.tune_rounded,
      color: Color(0xFF0D9488),
    ),
    ReadNextModule(
      number: 50,
      id: 'enterprise',
      title: 'Enterprise Tools',
      description:
          'Organisation policies, audit log export and workspace diagnostics for teams.',
      category: 'Pro Suite',
      isPro: true,
      icon: Icons.apartment_rounded,
      color: Color(0xFF334155),
    ),
  ];

  static List<ReadNextModule> get freeModules =>
      all.where((m) => !m.isPro).toList(growable: false);

  static List<ReadNextModule> get proModules =>
      all.where((m) => m.isPro).toList(growable: false);

  static ReadNextModule? byId(String id) {
    for (final module in all) {
      if (module.id == id) return module;
    }
    return null;
  }

  static ReadNextModule? byNumber(int number) {
    if (number < 1 || number > all.length) return null;
    return all[number - 1];
  }
}
