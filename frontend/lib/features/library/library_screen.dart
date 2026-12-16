import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/local_storage/file_storage.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';
import 'notes_dialog.dart';

enum LibraryViewFilter { all, recent, favorites, trash }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onOpenDocument,
    this.initialFilter = LibraryViewFilter.all,
  });

  final void Function(DocumentModel doc) onOpenDocument;
  final LibraryViewFilter initialFilter;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late LibraryViewFilter _filter;
  String? _selectedFolderId;
  String? _selectedTagId;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<DocumentModel> _filteredDocs = const [];
  bool _loading = false;
  bool _importing = false;
  int _queryRevision = 0;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    Future.microtask(_refreshQuery);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshQuery() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final revision = ++_queryRevision;
    setState(() => _loading = true);
    final docs = await ref
        .read(libraryRepoProvider)
        .listDocuments(
          user.id,
          folderId: _selectedFolderId,
          onlyFavorites: _filter == LibraryViewFilter.favorites,
          onlyRecent: _filter == LibraryViewFilter.recent,
          onlyTrash: _filter == LibraryViewFilter.trash,
          tagId: _selectedTagId,
          query: _searchQuery,
        );
    if (!mounted || revision != _queryRevision) return;
    setState(() {
      _filteredDocs = docs;
      _loading = false;
    });
  }

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      _searchQuery = val;
      _refreshQuery();
    });
  }

  Future<void> _importPdf() async {
    if (_importing) return;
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
    if (!mounted) return;
    setState(() => _importing = true);
    final imported = <String>[];
    final failures = <String>[];
    try {
      for (final picked in files) {
        try {
          final bytes = await picked.readAsBytes();
          final inspected = await ref.read(pdfEngineProvider).inspectPdf(bytes);
          await ref
              .read(libraryRepoProvider)
              .importPdfBytes(
                userId: user.id,
                fileName: picked.name,
                bytes: bytes,
                pageCount: inspected.pageCount,
                folderId: _selectedFolderId,
                extractedText: inspected.extractedText,
                isEncrypted: inspected.isEncrypted,
                hasPassword: inspected.isEncrypted,
              );
          imported.add(picked.name);
        } catch (e) {
          failures.add('${picked.name}: $e');
        }
      }
      await ref.read(libraryProvider.notifier).reload();
      await _refreshQuery();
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
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _createOrRenameFolder({FolderModel? existing}) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final ctrl = TextEditingController(text: existing?.name ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New Folder' : 'Rename Folder'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Folder name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref
          .read(libraryRepoProvider)
          .saveFolder(
            userId: user.id,
            id: existing?.id,
            name: ctrl.text.trim(),
          );
      await ref.read(libraryProvider.notifier).reload();
      await _refreshQuery();
    }
  }

  Future<void> _createTag() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'General');
    int selectedColor = 0xFF2563EB;
    const colors = [0xFF2563EB, 0xFFDC2626, 0xFF059669, 0xFFD97706, 0xFF7C3AED];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Create Tag'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Tag name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(labelText: 'Category'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: colors
                    .map(
                      (c) => InkWell(
                        onTap: () => setS(() => selectedColor = c),
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: Color(c),
                          child: selectedColor == c
                              ? const Icon(
                                  Icons.check,
                                  size: 16,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await ref
          .read(libraryRepoProvider)
          .saveTag(
            userId: user.id,
            name: nameCtrl.text.trim(),
            category: catCtrl.text.trim(),
            color: selectedColor,
          );
      await ref.read(libraryProvider.notifier).reload();
    }
  }

  Future<void> _moveToFolder(DocumentModel doc) async {
    final folders = ref.read(libraryProvider).folders;
    final picked = await showDialog<String?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Move "${doc.title}" to Folder'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, '__ROOT__'),
            child: const Text('No Folder (Root Library)'),
          ),
          ...folders.map(
            (f) => SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f.id),
              child: Row(
                children: [
                  Icon(Icons.folder_rounded, color: Color(f.color), size: 18),
                  const SizedBox(width: 8),
                  Text(f.name),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    final updated = picked == '__ROOT__'
        ? doc.copyWith(clearFolder: true)
        : doc.copyWith(folderId: picked);
    await ref.read(libraryRepoProvider).updateDocument(updated);
    await ref.read(libraryProvider.notifier).reload();
    await _refreshQuery();
  }

  Future<void> _assignTags(DocumentModel doc) async {
    final tags = ref.read(libraryProvider).tags;
    final chosen = doc.tagIds.toSet();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Assign Tags'),
          content: tags.isEmpty
              ? const Text('No tags yet. Create one first.')
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: tags
                      .map(
                        (t) => FilterChip(
                          label: Text('${t.name} (${t.category})'),
                          selected: chosen.contains(t.id),
                          onSelected: (v) => setS(
                            () => v ? chosen.add(t.id) : chosen.remove(t.id),
                          ),
                        ),
                      )
                      .toList(),
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await ref.read(libraryRepoProvider).setDocumentTags(doc, chosen.toList());
      await ref.read(libraryProvider.notifier).reload();
      await _refreshQuery();
    }
  }

  Future<void> _shareDoc(DocumentModel doc) async {
    final bytes = await LocalFileStorage.readBytes(
      doc.storageKey,
      localPath: doc.localPath,
    );
    if (bytes == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document bytes not found locally.')),
        );
      }
      return;
    }
    try {
      final hasLocal =
          !kIsWeb &&
          doc.localPath != null &&
          await File(doc.localPath!).exists();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            hasLocal
                ? XFile(doc.localPath!, mimeType: 'application/pdf')
                : XFile.fromData(
                    bytes,
                    name: doc.fileName,
                    mimeType: 'application/pdf',
                  ),
          ],
          text: 'Shared from ReadNext: ${doc.title}',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Share unavailable: $e')));
      }
    }
  }

  Future<void> _saveAsDoc(DocumentModel doc) async {
    final bytes = await LocalFileStorage.readBytes(
      doc.storageKey,
      localPath: doc.localPath,
    );
    if (bytes == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document bytes not found locally.')),
        );
      }
      return;
    }
    try {
      final saved = await FilePicker.saveFile(
        fileName: doc.fileName,
        bytes: bytes,
        mimeType: 'application/pdf',
        dialogTitle: 'Save PDF As',
      );
      if (saved != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF saved to $saved')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not export PDF: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final lib = ref.watch(libraryProvider);
    ref.listen(libraryProvider, (_, _) => _refreshQuery());
    if (user == null) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final df = DateFormat('MMM d, y');

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final pad = w < 600 ? 14.0 : 22.0;

        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: MaxWidthContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Bar: Search + Import + New Folder/Tag
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: w < 640 ? double.infinity : 360,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: _onSearchChanged,
                        decoration: InputDecoration(
                          hintText:
                              'Global search: title, folder, tag, PDF text...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _onSearchChanged('');
                                  },
                                  icon: const Icon(Icons.clear_rounded),
                                )
                              : null,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _importing ? null : _importPdf,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Import PDF'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _createOrRenameFolder(),
                          icon: const Icon(
                            Icons.create_new_folder_outlined,
                            size: 18,
                          ),
                          label: const Text('Folder'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _createTag,
                          icon: const Icon(Icons.new_label_outlined, size: 18),
                          label: const Text('Tag'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) => const NotesDialog(),
                          ),
                          icon: const Icon(Icons.note_alt_outlined, size: 18),
                          label: const Text('Notes'),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // View Tabs (All / Recent / Favorites / Trash)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('All Library'),
                      selected: _filter == LibraryViewFilter.all,
                      onSelected: (_) {
                        setState(() => _filter = LibraryViewFilter.all);
                        _refreshQuery();
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Recent'),
                      selected: _filter == LibraryViewFilter.recent,
                      onSelected: (_) {
                        setState(() => _filter = LibraryViewFilter.recent);
                        _refreshQuery();
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Favorites'),
                      selected: _filter == LibraryViewFilter.favorites,
                      onSelected: (_) {
                        setState(() => _filter = LibraryViewFilter.favorites);
                        _refreshQuery();
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Trash'),
                      selected: _filter == LibraryViewFilter.trash,
                      onSelected: (_) {
                        setState(() => _filter = LibraryViewFilter.trash);
                        _refreshQuery();
                      },
                    ),
                    if (_filter == LibraryViewFilter.recent)
                      TextButton.icon(
                        onPressed: () async {
                          await ref
                              .read(libraryRepoProvider)
                              .clearRecentHistory(user.id);
                          await _refreshQuery();
                        },
                        icon: const Icon(Icons.clear_all_rounded, size: 18),
                        label: const Text('Clear History'),
                      ),
                    if (_filter == LibraryViewFilter.trash &&
                        _filteredDocs.isNotEmpty)
                      TextButton.icon(
                        onPressed: () async {
                          await ref
                              .read(libraryRepoProvider)
                              .emptyTrash(user.id);
                          await ref.read(libraryProvider.notifier).reload();
                          await _refreshQuery();
                        },
                        icon: Icon(
                          Icons.delete_forever_rounded,
                          size: 18,
                          color: cs.error,
                        ),
                        label: Text(
                          'Empty Trash',
                          style: TextStyle(color: cs.error),
                        ),
                      ),
                  ],
                ),

                // Folders strip
                if (lib.folders.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('All Folders'),
                          selected: _selectedFolderId == null,
                          onSelected: (_) {
                            setState(() => _selectedFolderId = null);
                            _refreshQuery();
                          },
                        ),
                        const SizedBox(width: 8),
                        ...lib.folders.map(
                          (f) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InputChip(
                              avatar: Icon(
                                Icons.folder_rounded,
                                color: Color(f.color),
                                size: 17,
                              ),
                              label: Text(f.name),
                              selected: _selectedFolderId == f.id,
                              onSelected: (_) {
                                setState(
                                  () => _selectedFolderId =
                                      _selectedFolderId == f.id ? null : f.id,
                                );
                                _refreshQuery();
                              },
                              onDeleted: () async {
                                await ref
                                    .read(libraryRepoProvider)
                                    .deleteFolder(user.id, f.id);
                                if (_selectedFolderId == f.id) {
                                  _selectedFolderId = null;
                                }
                                await ref
                                    .read(libraryProvider.notifier)
                                    .reload();
                                await _refreshQuery();
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Tags strip
                if (lib.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: lib.tags
                          .map(
                            (t) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: InputChip(
                                avatar: CircleAvatar(
                                  backgroundColor: Color(t.color),
                                  radius: 6,
                                ),
                                label: Text('${t.name} • ${t.category}'),
                                selected: _selectedTagId == t.id,
                                onSelected: (_) {
                                  setState(
                                    () => _selectedTagId =
                                        _selectedTagId == t.id ? null : t.id,
                                  );
                                  _refreshQuery();
                                },
                                onDeleted: () async {
                                  await ref
                                      .read(libraryRepoProvider)
                                      .deleteTag(user.id, t.id);
                                  if (_selectedTagId == t.id) {
                                    _selectedTagId = null;
                                  }
                                  await ref
                                      .read(libraryProvider.notifier)
                                      .reload();
                                  await _refreshQuery();
                                },
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_filteredDocs.isEmpty)
                  EmptyStateCard(
                    icon: _filter == LibraryViewFilter.trash
                        ? Icons.delete_outline_rounded
                        : Icons.folder_open_rounded,
                    title: _filter == LibraryViewFilter.trash
                        ? 'Trash is empty'
                        : 'No matching PDFs found',
                    subtitle: _filter == LibraryViewFilter.trash
                        ? 'Deleted documents stay here for 30 days before auto-purge.'
                        : 'Import a PDF file or adjust your folder, tag, or search filters.',
                    action: _filter != LibraryViewFilter.trash
                        ? ElevatedButton.icon(
                            onPressed: _importPdf,
                            icon: const Icon(Icons.upload_file_rounded),
                            label: const Text('Import PDF'),
                          )
                        : null,
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _filteredDocs.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: ResponsiveBreakpoints.gridColumns(
                        w,
                        minItemWidth: 280,
                      ),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: 158,
                    ),
                    itemBuilder: (ctx, i) {
                      final doc = _filteredDocs[i];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _filter == LibraryViewFilter.trash
                              ? null
                              : () => widget.onOpenDocument(doc),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.picture_as_pdf_rounded,
                                      color: Color(0xFFDC2626),
                                      size: 22,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        doc.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (doc.isPinned)
                                      const Icon(
                                        Icons.push_pin_rounded,
                                        size: 16,
                                      ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        doc.isFavorite
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        color: doc.isFavorite
                                            ? Colors.amber.shade700
                                            : null,
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(libraryRepoProvider)
                                            .updateDocument(
                                              doc.copyWith(
                                                isFavorite: !doc.isFavorite,
                                              ),
                                            );
                                        await ref
                                            .read(libraryProvider.notifier)
                                            .reload();
                                        await _refreshQuery();
                                      },
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (action) async {
                                        final repo = ref.read(
                                          libraryRepoProvider,
                                        );
                                        if (action == 'open') {
                                          widget.onOpenDocument(doc);
                                        } else if (action == 'pin') {
                                          await repo.updateDocument(
                                            doc.copyWith(
                                              isPinned: !doc.isPinned,
                                            ),
                                          );
                                        } else if (action == 'move') {
                                          await _moveToFolder(doc);
                                        } else if (action == 'tags') {
                                          await _assignTags(doc);
                                        } else if (action == 'share') {
                                          await _shareDoc(doc);
                                        } else if (action == 'export') {
                                          await _saveAsDoc(doc);
                                        } else if (action == 'trash') {
                                          await repo.softDeleteDocument(doc);
                                        } else if (action == 'restore') {
                                          await repo.restoreDocument(doc);
                                        } else if (action == 'delete_forever') {
                                          await repo.permanentDeleteDocument(
                                            doc,
                                          );
                                        }
                                        await ref
                                            .read(libraryProvider.notifier)
                                            .reload();
                                        await _refreshQuery();
                                      },
                                      itemBuilder: (_) =>
                                          _filter == LibraryViewFilter.trash
                                          ? const [
                                              PopupMenuItem(
                                                value: 'restore',
                                                child: Text('Restore'),
                                              ),
                                              PopupMenuItem(
                                                value: 'delete_forever',
                                                child: Text(
                                                  'Delete Permanently',
                                                ),
                                              ),
                                            ]
                                          : [
                                              const PopupMenuItem(
                                                value: 'open',
                                                child: Text('Open Reader'),
                                              ),
                                              PopupMenuItem(
                                                value: 'pin',
                                                child: Text(
                                                  doc.isPinned
                                                      ? 'Unpin from Home'
                                                      : 'Pin to Home',
                                                ),
                                              ),
                                              const PopupMenuItem(
                                                value: 'move',
                                                child: Text('Move to Folder'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'tags',
                                                child: Text('Assign Tags'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'export',
                                                child: Text(
                                                  'Save As / Download',
                                                ),
                                              ),
                                              const PopupMenuItem(
                                                value: 'share',
                                                child: Text('Share PDF'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'trash',
                                                child: Text('Move to Trash'),
                                              ),
                                            ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${doc.pageCount} pages • ${(doc.fileSize / 1024).toStringAsFixed(1)} KB • ${df.format(DateTime.fromMillisecondsSinceEpoch(doc.updatedAt))}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Spacer(),
                                LinearProgressIndicator(
                                  value: doc.readingProgress.clamp(0.0, 1.0),
                                  minHeight: 5,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Page ${doc.lastPage}/${doc.pageCount}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                    Text(
                                      doc.syncStatus,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                  ],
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
          ),
        );
      },
    );
  }
}
