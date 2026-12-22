import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/app_models.dart';
import '../../services/file_service.dart';
import '../../services/library_service.dart';
import '../../state/library_provider.dart';
import '../widgets/tools/tool_common.dart';

enum LibrarySection { library, favorites, tags, trash }

/// Unified Library workspace powering:
/// Folders (Create/Edit/Delete), Move, Rename, Duplicate, Export/Download,
/// Favorites, Pin Documents, Colored Tags, Filename & Offline Text Search,
/// Trash/Restore/30-Day Cleanup, and Document Notes.
class LibraryScreen extends ConsumerStatefulWidget {
  final LibrarySection section;

  const LibraryScreen({super.key, this.section = LibrarySection.library});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String? _selectedFolderId;
  String? _selectedTag;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();
  bool _importing = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _title => switch (widget.section) {
    LibrarySection.library => 'My Library & Folders',
    LibrarySection.favorites => 'Favorites',
    LibrarySection.tags => 'Tags & Categories',
    LibrarySection.trash => 'Trash & Restore',
  };

  IconData get _icon => switch (widget.section) {
    LibrarySection.library => Icons.folder_special_outlined,
    LibrarySection.favorites => Icons.star_outline_rounded,
    LibrarySection.tags => Icons.sell_outlined,
    LibrarySection.trash => Icons.delete_outline_rounded,
  };

  Color get _accent => switch (widget.section) {
    LibrarySection.library => const Color(0xFFF59E0B),
    LibrarySection.favorites => const Color(0xFFEAB308),
    LibrarySection.tags => const Color(0xFF14B8A6),
    LibrarySection.trash => const Color(0xFFEF4444),
  };

  List<LibraryItem> _visibleItems(LibraryState library) {
    final List<LibraryItem> base;
    switch (widget.section) {
      case LibrarySection.library:
        if (_searchQuery.isNotEmpty) {
          final hits = ref.read(libraryProvider.notifier).searchItems(_searchQuery);
          base = hits
              .map((h) => h.item)
              .where((i) => _selectedFolderId == null || i.folderId == _selectedFolderId)
              .toList();
        } else {
          base = library.itemsInFolder(_selectedFolderId);
        }
      case LibrarySection.favorites:
        base = library.favoriteItems;
      case LibrarySection.tags:
        base = _selectedTag == null
            ? library.activeItems
            : library.itemsWithTag(_selectedTag!);
      case LibrarySection.trash:
        base = library.trashedItems;
    }
    if (_searchQuery.isNotEmpty && widget.section != LibrarySection.library) {
      final q = _searchQuery.toLowerCase();
      return base
          .where(
            (i) =>
                i.title.toLowerCase().contains(q) ||
                i.tags.any((t) => t.toLowerCase().contains(q)) ||
                (library.textIndex[i.id]?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    return base;
  }

  Future<void> _importPdfs() async {
    setState(() => _importing = true);
    try {
      final count = await ref
          .read(libraryProvider.notifier)
          .importDocuments(
            folderId: widget.section == LibrarySection.library
                ? _selectedFolderId
                : null,
          );
      if (!mounted) return;
      if (count == 0) {
        showToolSnack(
          context,
          'No new PDFs were imported (cancelled or already in your library).',
        );
      } else {
        showToolSnack(
          context,
          'Imported $count document${count == 1 ? '' : 's'} into your library.',
        );
      }
    } catch (e) {
      if (mounted) showToolSnack(context, 'Import failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _addSample() async {
    final item = await ref
        .read(libraryProvider.notifier)
        .addSampleDocument(
          folderId: widget.section == LibrarySection.library
              ? _selectedFolderId
              : null,
        );
    if (!mounted) return;
    if (item == null) {
      showToolSnack(context, 'Could not add the sample document.', isError: true);
    } else {
      showToolSnack(context, 'Added ${item.title} to your library.');
    }
  }

  Future<void> _createFolder() async {
    final result = await showDialog<({String name, int color})>(
      context: context,
      builder: (_) => const _NewFolderDialog(),
    );
    if (result == null) return;
    final folder = await ref
        .read(libraryProvider.notifier)
        .createFolder(result.name, colorValue: result.color);
    if (mounted) {
      setState(() => _selectedFolderId = folder.id);
      showToolSnack(context, 'Folder "${folder.name}" created.');
    }
  }

  Future<void> _renameFolder(LibraryFolder folder) async {
    final result = await showDialog<({String name, int color})>(
      context: context,
      builder: (_) => _FolderDialog(
        title: 'Edit folder',
        initialName: folder.name,
        initialColor: folder.colorValue,
        confirmLabel: 'Save',
      ),
    );
    if (result == null || !mounted) return;
    await ref
        .read(libraryProvider.notifier)
        .editFolder(folder.id, name: result.name, colorValue: result.color);
    if (mounted) showToolSnack(context, 'Folder "${result.name}" updated.');
  }

  Future<void> _deleteFolder(LibraryFolder folder) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete folder?'),
        content: Text(
          'Delete "${folder.name}"? Documents inside stay in your library without a folder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Folder'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await ref.read(libraryProvider.notifier).deleteFolder(folder.id);
    if (mounted && _selectedFolderId == folder.id) {
      setState(() => _selectedFolderId = null);
    }
  }

  Future<void> _addTag(LibraryItem item) async {
    final res = await showDialog<({String name, String category, int color})>(
      context: context,
      builder: (_) => const _TagDialog(),
    );
    if (res == null || !mounted) return;
    await ref.read(libraryProvider.notifier).addTag(
          item.id,
          res.name,
          category: res.category,
          colorValue: res.color,
        );
  }

  Future<void> _renameItem(LibraryItem item) async {
    final name = await _promptText(
      context,
      title: 'Rename document',
      label: 'Document title',
      initial: item.title,
    );
    if (name == null || !mounted) return;
    await ref.read(libraryProvider.notifier).renameDocument(item.id, name);
    if (mounted) showToolSnack(context, 'Renamed to "$name".');
  }

  Future<void> _duplicateItem(LibraryItem item) async {
    final copy = await ref
        .read(libraryProvider.notifier)
        .duplicateDocument(item.id);
    if (!mounted) return;
    if (copy == null) {
      showToolSnack(context, 'Could not duplicate "${item.title}".', isError: true);
    } else {
      showToolSnack(context, 'Created duplicate "${copy.title}".');
    }
  }

  Future<void> _exportItem(LibraryItem item) async {
    final bytes = await LibraryService.readItemBytes(item);
    if (bytes == null || bytes.isEmpty) {
      if (mounted) {
        showToolSnack(
          context,
          'PDF bytes for "${item.title}" are not available locally.',
          isError: true,
        );
      }
      return;
    }
    final fileName = item.title.toLowerCase().endsWith('.pdf')
        ? item.title
        : '${item.title}.pdf';
    final saved = await FileService.savePdfFile(
      fileName: fileName,
      bytes: bytes,
      dialogTitle: 'Export / Download PDF',
    );
    if (saved != null && mounted) {
      showToolSnack(context, 'Exported "$fileName".');
    }
  }

  Future<void> _openDocumentNotes(LibraryItem item) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _DocumentNotesDialog(item: item),
    );
  }

  Future<void> _moveToFolder(LibraryItem item) async {
    final library = ref.read(libraryProvider);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          'Move "${item.title}"',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, '__none__'),
            child: const Row(
              children: [
                Icon(Icons.folder_off_outlined, size: 18),
                SizedBox(width: 8),
                Text('No folder'),
              ],
            ),
          ),
          for (final folder in library.folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, folder.id),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_rounded,
                    size: 18,
                    color: Color(folder.colorValue),
                  ),
                  const SizedBox(width: 8),
                  Text(folder.name),
                ],
              ),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    await ref
        .read(libraryProvider.notifier)
        .moveToFolder(item.id, choice == '__none__' ? null : choice);
    if (mounted) showToolSnack(context, 'Moved "${item.title}".');
  }

  Future<void> _confirmEmptyTrash() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty Trash?'),
        content: const Text(
          'All documents in Trash will be removed from your library permanently. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await ref.read(libraryProvider.notifier).emptyTrash();
    if (mounted) showToolSnack(context, 'Trash emptied.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final library = ref.watch(libraryProvider);
    final items = _visibleItems(library);
    final folders = library.folders;

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          if (widget.section != LibrarySection.trash) ...[
            TextButton.icon(
              onPressed: _importing ? null : _importPdfs,
              icon: _importing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_upload_outlined, size: 18),
              label: const Text('Import PDFs'),
            ),
            IconButton(
              tooltip: 'Add sample document',
              onPressed: _importing ? null : _addSample,
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
          ] else if (library.trashedItems.isNotEmpty)
            TextButton.icon(
              onPressed: _confirmEmptyTrash,
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Empty Trash'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(libraryProvider.notifier).load(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            // Header banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  colors: [
                    _accent.withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.28 : 0.14,
                    ),
                    theme.cardColor,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: _accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _accent,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(_icon, color: Colors.white, size: 25),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _headerSubtitle(library, items.length),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Search bar (Filename + Offline PDF Text Search)
            TextField(
              key: const Key('library_search_field'),
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: InputDecoration(
                hintText: 'Search by filename, tag or offline PDF text…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),

            // Section-specific controls
            if (widget.section == LibrarySection.library) ...[
              _folderRow(library, folders),
              const SizedBox(height: 12),
            ],
            if (widget.section == LibrarySection.tags) ...[
              _tagFilterRow(library),
              const SizedBox(height: 12),
            ],
            if (widget.section == LibrarySection.trash) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_delete_outlined, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Items in Trash are automatically deleted permanently after 30 days.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final count = await ref
                            .read(libraryProvider.notifier)
                            .purgeExpiredTrash();
                        if (context.mounted) {
                          showToolSnack(
                            context,
                            count == 0
                                ? 'No expired trash items older than 30 days.'
                                : 'Purged $count expired item(s) older than 30 days.',
                          );
                        }
                      },
                      child: const Text('Run 30d Cleanup'),
                    ),
                  ],
                ),
              ),
            ],
            if (library.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: ToolEmptyState(
                  icon: _icon,
                  title: _emptyTitle(),
                  message: _emptyMessage(),
                  action: widget.section == LibrarySection.trash
                      ? null
                      : FilledButton.tonalIcon(
                          onPressed: _importing ? null : _importPdfs,
                          icon: const Icon(Icons.file_upload_outlined),
                          label: const Text('Import PDFs'),
                        ),
                ),
              )
            else
              for (final item in items)
                _LibraryItemCard(
                  item: item,
                  section: widget.section,
                  folderName: library.folderById(item.folderId)?.name,
                  tagColors: {
                    for (final tag in item.tags) tag: library.colorForTag(tag),
                  },
                  searchSnippet: _searchQuery.isEmpty
                      ? null
                      : _extractSnippet(library.textIndex[item.id], _searchQuery),
                  onOpen: () => openPdfInViewer(context, ref, item: item),
                  onToggleFavorite: () =>
                      ref.read(libraryProvider.notifier).toggleFavorite(item.id),
                  onTogglePin: () =>
                      ref.read(libraryProvider.notifier).togglePin(item.id),
                  onAddTag: () => _addTag(item),
                  onRemoveTag: (tag) =>
                      ref.read(libraryProvider.notifier).removeTag(item.id, tag),
                  onMove: () => _moveToFolder(item),
                  onRename: () => _renameItem(item),
                  onDuplicate: () => _duplicateItem(item),
                  onExport: () => _exportItem(item),
                  onNotes: () => _openDocumentNotes(item),
                  onTrash: () async {
                    await ref.read(libraryProvider.notifier).trashItem(item.id);
                    if (context.mounted) {
                      showToolSnack(
                        context,
                        'Moved "${item.title}" to Trash.',
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () => ref
                              .read(libraryProvider.notifier)
                              .restoreItem(item.id),
                        ),
                      );
                    }
                  },
                  onRestore: () async {
                    await ref.read(libraryProvider.notifier).restoreItem(item.id);
                    if (context.mounted) {
                      showToolSnack(context, 'Restored "${item.title}".');
                    }
                  },
                  onDeleteForever: () async {
                    await ref
                        .read(libraryProvider.notifier)
                        .deleteForever(item.id);
                    if (context.mounted) {
                      showToolSnack(context, 'Deleted "${item.title}" forever.');
                    }
                  },
                ),
          ],
        ),
      ),
    );
  }

  String _headerSubtitle(LibraryState library, int visible) {
    final sizeMb = (library.totalSizeBytes / (1024 * 1024)).toStringAsFixed(2);
    switch (widget.section) {
      case LibrarySection.library:
        return '$visible document(s) shown · ${library.folders.length} folder(s) · $sizeMb MB total';
      case LibrarySection.favorites:
        return '$visible starred document(s) · tap the star on any library item to pin it here';
      case LibrarySection.tags:
        return '${library.allTags.length} tag(s) across ${library.activeItems.length} document(s)';
      case LibrarySection.trash:
        return '$visible item(s) in Trash · restore them or delete permanently';
    }
  }

  String _emptyTitle() => switch (widget.section) {
    LibrarySection.library =>
      _selectedFolderId == null ? 'Your library is empty' : 'This folder is empty',
    LibrarySection.favorites => 'No favorites yet',
    LibrarySection.tags => _selectedTag == null
        ? 'No tagged documents yet'
        : 'No documents tagged "$_selectedTag"',
    LibrarySection.trash => 'Trash is empty',
  };

  String _emptyMessage() => switch (widget.section) {
    LibrarySection.library =>
      'Import PDFs from your device or add a sample document to start building your organised workspace.',
    LibrarySection.favorites =>
      'Star documents in My Library to keep your most-used files one tap away.',
    LibrarySection.tags =>
      'Open a document\'s menu in My Library and choose "Add tag" to categorise it.',
    LibrarySection.trash =>
      'Deleted library documents appear here first so you can restore them by mistake.',
  };

  Widget _folderRow(LibraryState library, List<LibraryFolder> folders) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              avatar: const Icon(Icons.apps_rounded, size: 16),
              label: Text('All (${library.activeItems.length})'),
              selected: _selectedFolderId == null,
              onSelected: (_) => setState(() => _selectedFolderId = null),
            ),
          ),
          for (final folder in folders)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InputChip(
                avatar: Icon(
                  Icons.folder_rounded,
                  size: 16,
                  color: Color(folder.colorValue),
                ),
                label: Text(
                  '${folder.name} (${library.countInFolder(folder.id)})',
                ),
                selected: _selectedFolderId == folder.id,
                showCheckmark: false,
                selectedColor: Color(
                  folder.colorValue,
                ).withValues(alpha: 0.18),
                onSelected: (_) => setState(() => _selectedFolderId = folder.id),
              ),
            ),
          if (_selectedFolderId != null) ...[
            Builder(
              builder: (context) {
                final folder = library.folderById(_selectedFolderId);
                if (folder == null) return const SizedBox.shrink();
                return Row(
                  children: [
                    IconButton(
                      tooltip: 'Rename folder',
                      icon: const Icon(Icons.drive_file_rename_outline, size: 18),
                      onPressed: () => _renameFolder(folder),
                    ),
                    IconButton(
                      tooltip: 'Delete folder',
                      icon: const Icon(
                        Icons.folder_delete_outlined,
                        size: 18,
                        color: Colors.red,
                      ),
                      onPressed: () => _deleteFolder(folder),
                    ),
                  ],
                );
              },
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: ActionChip(
              avatar: const Icon(Icons.create_new_folder_outlined, size: 16),
              label: const Text('New folder'),
              onPressed: _createFolder,
            ),
          ),
          if (folders.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Center(
                child: Text(
                  'Create folders like Work, Personal or Study',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String? _extractSnippet(String? fullText, String query) {
    if (fullText == null || fullText.isEmpty || query.isEmpty) return null;
    final idx = fullText.toLowerCase().indexOf(query.toLowerCase());
    if (idx < 0) return null;
    final start = (idx - 35).clamp(0, fullText.length);
    final end = (idx + query.length + 65).clamp(0, fullText.length);
    final raw = fullText
        .substring(start, end)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return '${start > 0 ? '...' : ''}$raw${end < fullText.length ? '...' : ''}';
  }

  Widget _tagFilterRow(LibraryState library) {
    final tags = library.allTags;
    if (tags.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: Text('All tags (${library.activeItems.length})'),
          selected: _selectedTag == null,
          onSelected: (_) => setState(() => _selectedTag = null),
        ),
        for (final tag in tags)
          ChoiceChip(
            avatar: CircleAvatar(
              radius: 6,
              backgroundColor: Color(library.colorForTag(tag)),
            ),
            label: Text(tag),
            selected: _selectedTag == tag,
            onSelected: (_) => setState(() => _selectedTag = tag),
          ),
      ],
    );
  }
}

class _LibraryItemCard extends StatelessWidget {
  final LibraryItem item;
  final LibrarySection section;
  final String? folderName;
  final Map<String, int> tagColors;
  final String? searchSnippet;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTogglePin;
  final VoidCallback onAddTag;
  final void Function(String tag) onRemoveTag;
  final VoidCallback onMove;
  final VoidCallback onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onExport;
  final VoidCallback onNotes;
  final VoidCallback onTrash;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  const _LibraryItemCard({
    required this.item,
    required this.section,
    this.folderName,
    this.tagColors = const {},
    this.searchSnippet,
    required this.onOpen,
    required this.onToggleFavorite,
    required this.onTogglePin,
    required this.onAddTag,
    required this.onRemoveTag,
    required this.onMove,
    required this.onRename,
    required this.onDuplicate,
    required this.onExport,
    required this.onNotes,
    required this.onTrash,
    required this.onRestore,
    required this.onDeleteForever,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTrash = section == LibrarySection.trash;
    final daysLeft = item.daysUntilPurge;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.isPinned && !isTrash
              ? theme.colorScheme.primary.withValues(alpha: 0.45)
              : theme.dividerColor.withValues(alpha: 0.55),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: isTrash ? null : onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (isTrash ? const Color(0xFFEF4444) : const Color(0xFF2563EB))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  isTrash
                      ? Icons.delete_outline_rounded
                      : Icons.picture_as_pdf_outlined,
                  color: isTrash
                      ? const Color(0xFFEF4444)
                      : const Color(0xFF2563EB),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (item.isPinned && !isTrash) ...[
                          Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (item.pageCount > 0) '${item.pageCount} pages',
                        if (item.lastPage > 1 && !isTrash)
                          'p.${item.lastPage}/${item.pageCount}',
                        item.sizeLabel,
                        if (folderName != null) '📁 $folderName',
                        if (isTrash && daysLeft != null)
                          'Auto-deletes in $daysLeft d',
                        if (item.isSampleFallback && !item.hasLocalFile)
                          'sample (in-memory)',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                    if (searchSnippet != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        searchSnippet!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                    if (item.tags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          for (final tag in item.tags)
                            InputChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              avatar: CircleAvatar(
                                radius: 5,
                                backgroundColor: Color(
                                  tagColors[tag] ?? 0xFF2563EB,
                                ),
                              ),
                              label: Text(
                                tag,
                                style: const TextStyle(fontSize: 10.5),
                              ),
                              onDeleted: isTrash
                                  ? null
                                  : () => onRemoveTag(tag),
                              deleteIcon: const Icon(Icons.close, size: 13),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (isTrash) ...[
                IconButton(
                  tooltip: 'Restore',
                  onPressed: onRestore,
                  icon: const Icon(
                    Icons.restore_from_trash_rounded,
                    color: Color(0xFF059669),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete forever',
                  onPressed: onDeleteForever,
                  icon: const Icon(
                    Icons.delete_forever_rounded,
                    color: Colors.red,
                  ),
                ),
              ] else ...[
                IconButton(
                  tooltip: item.isPinned ? 'Unpin document' : 'Pin document',
                  onPressed: onTogglePin,
                  icon: Icon(
                    item.isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    size: 19,
                    color: item.isPinned
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                IconButton(
                  tooltip: item.isFavorite
                      ? 'Remove from favorites'
                      : 'Add to favorites',
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    item.isFavorite
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: item.isFavorite
                        ? const Color(0xFFEAB308)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More actions',
                  onSelected: (value) {
                    switch (value) {
                      case 'open':
                        onOpen();
                      case 'notes':
                        onNotes();
                      case 'rename':
                        onRename();
                      case 'duplicate':
                        onDuplicate();
                      case 'export':
                        onExport();
                      case 'tag':
                        onAddTag();
                      case 'move':
                        onMove();
                      case 'trash':
                        onTrash();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'open',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.menu_book_outlined, size: 19),
                        title: Text('Open in Viewer'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'notes',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.sticky_note_2_outlined, size: 19),
                        title: Text('Document Notes'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'rename',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.drive_file_rename_outline, size: 19),
                        title: Text('Rename'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.file_copy_outlined, size: 19),
                        title: Text('Duplicate'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'export',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.download_outlined, size: 19),
                        title: Text('Export / Download PDF'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'tag',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.sell_outlined, size: 19),
                        title: Text('Add colored tag'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'move',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.drive_file_move_outline, size: 19),
                        title: Text('Move to folder'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'trash',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: Colors.red,
                        ),
                        title: Text('Move to Trash'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NewFolderDialog extends StatelessWidget {
  const _NewFolderDialog();

  @override
  Widget build(BuildContext context) => const _FolderDialog(
        title: 'New folder',
        initialName: '',
        initialColor: 0xFF2563EB,
        confirmLabel: 'Create Folder',
      );
}

class _FolderDialog extends StatefulWidget {
  final String title;
  final String initialName;
  final int initialColor;
  final String confirmLabel;

  const _FolderDialog({
    required this.title,
    required this.initialName,
    required this.initialColor,
    required this.confirmLabel,
  });

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  late final TextEditingController _controller;
  late int _color;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _color = widget.initialColor;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('folder_name_field'),
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Folder name',
                hintText: 'e.g. Work, Invoices, Study',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) {
                  Navigator.pop(context, (name: v.trim(), color: _color));
                }
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in LibraryNotifier.folderColors)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == c
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.4,
                        ),
                      ),
                      child: _color == c
                          ? const Icon(Icons.check, color: Colors.white, size: 16)
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('folder_create_button'),
          onPressed: () {
            final name = _controller.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, (name: name, color: _color));
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _TagDialog extends StatefulWidget {
  const _TagDialog();

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  final _nameCtrl = TextEditingController();
  final _catCtrl = TextEditingController(text: 'General');
  int _color = LibraryNotifier.folderColors.first;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add colored tag'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Tag name',
                hintText: 'e.g. invoice, urgent, 2026',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _catCtrl,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in LibraryNotifier.folderColors)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == c
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.2,
                        ),
                      ),
                      child: _color == c
                          ? const Icon(Icons.check, color: Colors.white, size: 15)
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final clean = _nameCtrl.text.trim();
            if (clean.isEmpty) return;
            final cat = _catCtrl.text.trim().isEmpty
                ? 'General'
                : _catCtrl.text.trim();
            Navigator.pop(context, (name: clean, category: cat, color: _color));
          },
          child: const Text('Add Tag'),
        ),
      ],
    );
  }
}

class _DocumentNotesDialog extends ConsumerStatefulWidget {
  final LibraryItem item;
  const _DocumentNotesDialog({required this.item});

  @override
  ConsumerState<_DocumentNotesDialog> createState() =>
      _DocumentNotesDialogState();
}

class _DocumentNotesDialogState extends ConsumerState<_DocumentNotesDialog> {
  List<DocumentNoteModel> _notes = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final notes = await ref
        .read(libraryProvider.notifier)
        .listNotesForDocument(widget.item.id);
    if (mounted) {
      setState(() {
        _notes = notes;
        _loading = false;
      });
    }
  }

  Future<void> _editNote({DocumentNoteModel? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final pageCtrl = TextEditingController(
      text: '${existing?.pageNumber ?? widget.item.lastPage}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New Document Note' : 'Edit Note'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: pageCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Page number'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: contentCtrl,
                minLines: 3,
                maxLines: 7,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true &&
        titleCtrl.text.trim().isNotEmpty &&
        contentCtrl.text.trim().isNotEmpty) {
      await ref.read(libraryProvider.notifier).saveNoteForDocument(
            id: existing?.id,
            documentId: widget.item.id,
            pageNumber: int.tryParse(pageCtrl.text.trim()) ?? 1,
            title: titleCtrl.text.trim(),
            content: contentCtrl.text.trim(),
          );
      await _reload();
    }
    titleCtrl.dispose();
    contentCtrl.dispose();
    pageCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Notes · ${widget.item.title}'),
      content: SizedBox(
        width: 480,
        height: 360,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _notes.isEmpty
                ? const Center(
                    child: Text(
                      'No notes yet for this document. Tap "New Note" to add one.',
                    ),
                  )
                : ListView.separated(
                    itemCount: _notes.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final n = _notes[index];
                      return ListTile(
                        title: Text('${n.title} (p.${n.pageNumber})'),
                        subtitle: Text(
                          n.content,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _editNote(existing: n),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            await ref
                                .read(libraryProvider.notifier)
                                .deleteNoteForDocument(n.id);
                            await _reload();
                          },
                        ),
                      );
                    },
                  ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: () => _editNote(),
          icon: const Icon(Icons.add),
          label: const Text('New Note'),
        ),
      ],
    );
  }
}

Future<String?> _promptText(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String? initial,
}) async {
  final controller = TextEditingController(text: initial ?? '');
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 340,
        child: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (v) {
            final clean = v.trim();
            Navigator.pop(ctx, clean.isEmpty ? null : clean);
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final clean = controller.text.trim();
            Navigator.pop(ctx, clean.isEmpty ? null : clean);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}
