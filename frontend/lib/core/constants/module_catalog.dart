import 'package:material_ui/material_ui.dart';

enum ModuleCategory {
  library('Library & Organization'),
  reader('PDF Reader & Annotations'),
  tools('PDF Tools & Conversion'),
  securityOffline('Security, Offline & System'),
  proSuite('Pro & Enterprise Suite');

  const ModuleCategory(this.label);
  final String label;
}

class ReadNextModule {
  const ReadNextModule({
    required this.number,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.isPro,
    required this.icon,
  });

  final int number;
  final String id;
  final String title;
  final String subtitle;
  final ModuleCategory category;
  final bool isPro;
  final IconData icon;
}

class ModuleCatalog {
  ModuleCatalog._();

  static const List<ReadNextModule> allModules = [
    // Free 01–35
    ReadNextModule(number: 1, id: '01_dashboard', title: 'Dashboard & Home', subtitle: 'Quick actions, stats, recent docs & activity', category: ModuleCategory.library, isPro: false, icon: Icons.dashboard_rounded),
    ReadNextModule(number: 2, id: '02_recent', title: 'Recent Documents', subtitle: 'One-tap reopen, activity log & clear history', category: ModuleCategory.library, isPro: false, icon: Icons.history_rounded),
    ReadNextModule(number: 3, id: '03_folders', title: 'My Library / Folders', subtitle: 'Create, rename, delete & organize folders', category: ModuleCategory.library, isPro: false, icon: Icons.folder_rounded),
    ReadNextModule(number: 4, id: '04_favorites', title: 'Favorites', subtitle: 'Star documents and pin shortcuts to home', category: ModuleCategory.library, isPro: false, icon: Icons.star_rounded),
    ReadNextModule(number: 5, id: '05_search', title: 'Global Search', subtitle: 'Fast filename, folder, tag & indexed text search', category: ModuleCategory.library, isPro: false, icon: Icons.search_rounded),
    ReadNextModule(number: 6, id: '06_tags', title: 'Tags & Categories', subtitle: 'Custom colored tags & category filtering', category: ModuleCategory.library, isPro: false, icon: Icons.label_rounded),
    ReadNextModule(number: 7, id: '07_trash', title: 'Trash & Restore', subtitle: 'Soft delete, restore & permanent cleanup', category: ModuleCategory.library, isPro: false, icon: Icons.delete_outline_rounded),
    ReadNextModule(number: 8, id: '08_single_page', title: 'PDF Reader – Single Page', subtitle: 'Clean single-page reading & navigation', category: ModuleCategory.reader, isPro: false, icon: Icons.article_outlined),
    ReadNextModule(number: 9, id: '09_continuous', title: 'PDF Reader – Continuous', subtitle: 'Smooth vertical scroll for large PDFs', category: ModuleCategory.reader, isPro: false, icon: Icons.view_day_outlined),
    ReadNextModule(number: 10, id: '10_book_zoom', title: 'Book View & Zoom', subtitle: 'Two-page spread, zoom & fit-to-width/page', category: ModuleCategory.reader, isPro: false, icon: Icons.menu_book_rounded),
    ReadNextModule(number: 11, id: '11_fullscreen_night', title: 'Fullscreen & Night Mode', subtitle: 'Distraction-free fullscreen & light/dark reading', category: ModuleCategory.reader, isPro: false, icon: Icons.dark_mode_outlined),
    ReadNextModule(number: 12, id: '12_bookmarks', title: 'Bookmarks', subtitle: 'Add, remove & jump to bookmarked pages', category: ModuleCategory.reader, isPro: false, icon: Icons.bookmark_border_rounded),
    ReadNextModule(number: 13, id: '13_toc', title: 'Table of Contents', subtitle: 'Navigate PDF outline & sections', category: ModuleCategory.reader, isPro: false, icon: Icons.toc_rounded),
    ReadNextModule(number: 14, id: '14_in_pdf_search', title: 'Text Search in PDF', subtitle: 'Find & highlight text matches inside PDFs', category: ModuleCategory.reader, isPro: false, icon: Icons.find_in_page_rounded),
    ReadNextModule(number: 15, id: '15_text_selection', title: 'Text Selection & Copy', subtitle: 'Extract & copy PDF text with scanned fallback', category: ModuleCategory.reader, isPro: false, icon: Icons.content_copy_rounded),
    ReadNextModule(number: 16, id: '16_highlights', title: 'Highlights', subtitle: 'Color-coded highlights saved per page', category: ModuleCategory.reader, isPro: false, icon: Icons.border_color_rounded),
    ReadNextModule(number: 17, id: '17_notes', title: 'Notes & Comments', subtitle: 'Page-specific notes & persisted comments', category: ModuleCategory.reader, isPro: false, icon: Icons.sticky_note_2_outlined),
    ReadNextModule(number: 18, id: '18_draw_shapes', title: 'Draw & Shapes', subtitle: 'Freehand pen, lines, rectangles & circles', category: ModuleCategory.reader, isPro: false, icon: Icons.draw_rounded),
    ReadNextModule(number: 19, id: '19_stamps', title: 'Stamps', subtitle: 'Predefined stamps positioned on PDF pages', category: ModuleCategory.reader, isPro: false, icon: Icons.approval_rounded),
    ReadNextModule(number: 20, id: '20_merge', title: 'Merge PDF', subtitle: 'Combine & reorder multiple PDFs into one', category: ModuleCategory.tools, isPro: false, icon: Icons.call_merge_rounded),
    ReadNextModule(number: 21, id: '21_split', title: 'Split PDF', subtitle: 'Split by page ranges or individual pages', category: ModuleCategory.tools, isPro: false, icon: Icons.call_split_rounded),
    ReadNextModule(number: 22, id: '22_compress', title: 'Compress PDF', subtitle: 'Reduce file size with quality presets', category: ModuleCategory.tools, isPro: false, icon: Icons.compress_rounded),
    ReadNextModule(number: 23, id: '23_rotate', title: 'Rotate PDF', subtitle: 'Rotate individual or selected pages & save', category: ModuleCategory.tools, isPro: false, icon: Icons.rotate_right_rounded),
    ReadNextModule(number: 24, id: '24_extract', title: 'Extract Pages & Images', subtitle: 'Export selected pages & embedded images', category: ModuleCategory.tools, isPro: false, icon: Icons.collections_outlined),
    ReadNextModule(number: 25, id: '25_reorder_delete', title: 'Delete / Reorder Pages', subtitle: 'Preview, rearrange or remove PDF pages', category: ModuleCategory.tools, isPro: false, icon: Icons.reorder_rounded),
    ReadNextModule(number: 26, id: '26_watermark', title: 'Watermark', subtitle: 'Custom text watermark, size, position & opacity', category: ModuleCategory.tools, isPro: false, icon: Icons.branding_watermark_outlined),
    ReadNextModule(number: 27, id: '27_page_numbers', title: 'Page Numbers & Header/Footer', subtitle: 'Custom numbering, headers & footers', category: ModuleCategory.tools, isPro: false, icon: Icons.format_list_numbered_rounded),
    ReadNextModule(number: 28, id: '28_images_to_pdf', title: 'Images to PDF', subtitle: 'Combine & arrange images into a PDF', category: ModuleCategory.tools, isPro: false, icon: Icons.picture_as_pdf_rounded),
    ReadNextModule(number: 29, id: '29_pdf_to_images', title: 'PDF to Images', subtitle: 'Export PDF pages as PNG or JPEG images', category: ModuleCategory.tools, isPro: false, icon: Icons.image_outlined),
    ReadNextModule(number: 30, id: '30_password_protect', title: 'Password Protect', subtitle: 'Lock PDFs with open password & unlock', category: ModuleCategory.securityOffline, isPro: false, icon: Icons.lock_outline_rounded),
    ReadNextModule(number: 31, id: '31_permissions', title: 'Permissions & Encryption', subtitle: 'Print, copy, edit restrictions & encryption', category: ModuleCategory.securityOffline, isPro: false, icon: Icons.enhanced_encryption_outlined),
    ReadNextModule(number: 32, id: '32_offline_sync', title: 'Offline Mode & Sync', subtitle: 'SQLite local-first & PostgreSQL sync engine', category: ModuleCategory.securityOffline, isPro: false, icon: Icons.cloud_sync_outlined),
    ReadNextModule(number: 33, id: '33_share', title: 'File Attachments & Share', subtitle: 'Import, export & OS share sheets', category: ModuleCategory.securityOffline, isPro: false, icon: Icons.ios_share_rounded),
    ReadNextModule(number: 34, id: '34_settings', title: 'Settings & Security', subtitle: 'Profile, password, themes, storage & plans', category: ModuleCategory.securityOffline, isPro: false, icon: Icons.settings_outlined),
    ReadNextModule(number: 35, id: '35_export_history', title: 'PDF Export & History', subtitle: 'Export modified PDFs & operation audit trail', category: ModuleCategory.securityOffline, isPro: false, icon: Icons.receipt_long_outlined),

    // Pro 36–50
    ReadNextModule(number: 36, id: '36_advanced_editor', title: 'Advanced PDF Editor', subtitle: 'Edit page text overlays, images & layout', category: ModuleCategory.proSuite, isPro: true, icon: Icons.edit_document),
    ReadNextModule(number: 37, id: '37_digital_signature', title: 'Digital Signature', subtitle: 'Draw, place & validate signatures on PDFs', category: ModuleCategory.proSuite, isPro: true, icon: Icons.draw_outlined),
    ReadNextModule(number: 38, id: '38_ocr', title: 'Smart OCR (EN / HI / MR)', subtitle: 'Extract English, Hindi & Marathi text from scans', category: ModuleCategory.proSuite, isPro: true, icon: Icons.document_scanner_outlined),
    ReadNextModule(number: 39, id: '39_pdf_to_office', title: 'PDF to Word / Excel / PPT', subtitle: 'Convert PDFs into DOCX, XLSX & PPTX files', category: ModuleCategory.proSuite, isPro: true, icon: Icons.transform_rounded),
    ReadNextModule(number: 40, id: '40_compare_pdfs', title: 'Compare PDFs', subtitle: 'Side-by-side page diff & change detection', category: ModuleCategory.proSuite, isPro: true, icon: Icons.compare_rounded),
    ReadNextModule(number: 41, id: '41_repair_pdf', title: 'Repair PDF', subtitle: 'Diagnose & rebuild damaged PDF structure', category: ModuleCategory.proSuite, isPro: true, icon: Icons.build_circle_outlined),
    ReadNextModule(number: 42, id: '42_batch_process', title: 'Batch Process', subtitle: 'Apply PDF operations across multiple files', category: ModuleCategory.proSuite, isPro: true, icon: Icons.layers_rounded),
    ReadNextModule(number: 43, id: '43_forms', title: 'Form Fill & Create Forms', subtitle: 'Create & fill validated PDF form fields', category: ModuleCategory.proSuite, isPro: true, icon: Icons.dynamic_form_outlined),
    ReadNextModule(number: 44, id: '44_redact_pro', title: 'Redact & Secure Pro', subtitle: 'Permanently scrub sensitive content from PDFs', category: ModuleCategory.proSuite, isPro: true, icon: Icons.visibility_off_outlined),
    ReadNextModule(number: 45, id: '45_advanced_convert', title: 'Advanced Convert & Layout', subtitle: 'Custom page sizes, margins, DPI & history', category: ModuleCategory.proSuite, isPro: true, icon: Icons.tune_rounded),
    ReadNextModule(number: 46, id: '46_cloud_workspace', title: 'Unlimited Workspace & Backup', subtitle: 'Workspaces & explicit user-controlled backup', category: ModuleCategory.proSuite, isPro: true, icon: Icons.cloud_upload_outlined),
    ReadNextModule(number: 47, id: '47_collaboration', title: 'Collaboration & Sharing', subtitle: 'Permissions & shared workspace access', category: ModuleCategory.proSuite, isPro: true, icon: Icons.group_add_outlined),
    ReadNextModule(number: 48, id: '48_analytics', title: 'Advanced Analytics & History', subtitle: 'Reading stats, charts & operation insights', category: ModuleCategory.proSuite, isPro: true, icon: Icons.insights_rounded),
    ReadNextModule(number: 49, id: '49_customization', title: 'Advanced Customization', subtitle: 'Custom accent palettes, reader & dashboard layout', category: ModuleCategory.proSuite, isPro: true, icon: Icons.palette_outlined),
    ReadNextModule(number: 50, id: '50_enterprise', title: 'Enterprise Tools', subtitle: 'RBAC, user administration & audit history', category: ModuleCategory.proSuite, isPro: true, icon: Icons.admin_panel_settings_outlined),
  ];
}
