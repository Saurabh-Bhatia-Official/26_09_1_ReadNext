import 'dart:convert';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';
import 'package:printing/printing.dart';

import '../../core/local_storage/file_storage.dart';
import '../../core/services/pdf_text_extractor.dart';
import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';

enum ReaderViewMode { continuous, singlePage, bookSpread }

enum AnnotationTool {
  none,
  highlight,
  note,
  pen,
  line,
  rect,
  circle,
  stamp,
  eraser,
}

class PdfReaderScreen extends ConsumerStatefulWidget {
  const PdfReaderScreen({super.key, required this.document});

  final DocumentModel document;

  @override
  ConsumerState<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends ConsumerState<PdfReaderScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final TransformationController _zoomController = TransformationController();
  final ScrollController _scrollController = ScrollController();
  final _searchCtrl = TextEditingController();

  Uint8List? _pdfBytes;
  PdfDocument? _pdfDoc;
  final Map<int, ({Uint8List bytes, double width, double height})> _pageCache =
      {};
  final Set<int> _renderingPages = {};
  final Map<int, GlobalKey> _pageKeys = {};

  bool _loading = true;
  String? _loadError;
  late int _currentPage;
  int _totalPages = 1;
  double _zoomFactor = 1.0;

  ReaderViewMode _viewMode = ReaderViewMode.continuous;
  bool _nightMode = false;
  bool _fullscreen = false;
  bool _showSidePanel = false;
  int _sidePanelTab = 0; // 0: Bookmarks, 1: TOC, 2: Annotations, 3: Select Text

  // Search
  bool _showSearchBar = false;
  List<String> _pageTexts = const [];
  List<({int pageNumber, String snippet})> _searchMatches = const [];
  int _activeMatchIdx = 0;

  // Outline / Annotations / Bookmarks
  List<({String title, int pageNumber, int level})> _outline = const [];
  List<BookmarkModel> _bookmarks = const [];
  List<AnnotationModel> _annotations = const [];

  AnnotationTool _activeTool = AnnotationTool.none;
  Color _activeColor = const Color(0xFFFDE047);
  double _strokeWidth = 3.0;
  String _activeStamp = 'APPROVED';

  int? _drawingPageIndex;
  final List<Offset> _activeNormPoints = [];
  Offset? _dragStartNorm;
  Offset? _dragEndNorm;

  @override
  void initState() {
    super.initState();
    _totalPages = math.max(1, widget.document.pageCount);
    _currentPage = widget.document.lastPage.clamp(1, _totalPages);
    _viewMode = ref.read(appearanceProvider).defaultContinuousScroll
        ? ReaderViewMode.continuous
        : ReaderViewMode.singlePage;
    Future.microtask(_loadDocument);
  }

  @override
  void dispose() {
    _zoomController.dispose();
    _scrollController.dispose();
    _searchCtrl.dispose();
    _pdfDoc?.close();
    super.dispose();
  }

  Future<void> _loadDocument() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final bytes = await LocalFileStorage.readBytes(
        widget.document.storageKey,
        localPath: widget.document.localPath,
      );
      if (bytes == null) {
        setState(() {
          _loading = false;
          _loadError = 'PDF file bytes not found in local storage.';
        });
        return;
      }

      final parsed = PdfTextExtractor.parse(bytes);
      if (parsed.pageCount < 1) {
        throw const FormatException('PDF has no readable pages.');
      }
      PdfDocument? openedDoc;
      int total = parsed.pageCount;
      String? password;
      final requiresPassword =
          widget.document.hasPassword || parsed.isEncrypted;
      if (requiresPassword) {
        password = await _promptPdfPassword();
      }
      if (!kIsWeb || requiresPassword) {
        try {
          openedDoc = await PdfDocument.openData(bytes, password: password);
          total = openedDoc.pagesCount;
        } catch (_) {
          if (requiresPassword && password != null && password.isNotEmpty) {
            final retryPwd = await _promptPdfPassword();
            if (retryPwd != null && retryPwd.isNotEmpty) {
              try {
                openedDoc = await PdfDocument.openData(
                  bytes,
                  password: retryPwd,
                );
                total = openedDoc.pagesCount;
              } catch (_) {}
            }
          }
          // On web, render unencrypted files through Printing.raster.
        }
      }

      await _reloadAnnotationsAndBookmarks();
      if (mounted) {
        setState(() {
          _pdfBytes = bytes;
          _pdfDoc = openedDoc;
          _totalPages = total;
          _currentPage = _currentPage.clamp(1, total);
          _pageTexts = parsed.pageTexts;
          _outline = parsed.outlineTitles;
          _loading = false;
        });
      }
      await ref
          .read(libraryRepoProvider)
          .markOpened(widget.document, _currentPage);
      await _preloadPage(_currentPage);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'Failed to open PDF: $e';
        });
      }
    }
  }

  Future<String?> _promptPdfPassword() async {
    if (!mounted) return null;
    final ctrl = TextEditingController();
    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Password-Protected PDF'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Enter PDF open password',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return res;
  }

  Future<void> _preloadPage(int pageNumber) async {
    if (_pageCache.containsKey(pageNumber) ||
        _renderingPages.contains(pageNumber) ||
        _pdfBytes == null) {
      return;
    }
    _renderingPages.add(pageNumber);
    try {
      if (_pdfDoc != null &&
          pageNumber >= 1 &&
          pageNumber <= _pdfDoc!.pagesCount) {
        final page = await _pdfDoc!.getPage(pageNumber);
        try {
          final img = await page.render(
            width: (page.width * 1.8).clamp(240, 2200),
            height: (page.height * 1.8).clamp(240, 2800),
            format: PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
          if (img != null && mounted) {
            setState(() {
              _pageCache[pageNumber] = (
                bytes: img.bytes,
                width: page.width,
                height: page.height,
              );
            });
          }
        } finally {
          await page.close();
        }
      } else if (_pdfBytes != null) {
        int idx = 1;
        await for (final rp in Printing.raster(_pdfBytes!, dpi: 120)) {
          if (idx == pageNumber) {
            final png = await rp.toPng();
            if (mounted) {
              setState(() {
                _pageCache[pageNumber] = (
                  bytes: png,
                  width: rp.width.toDouble(),
                  height: rp.height.toDouble(),
                );
              });
            }
            break;
          }
          idx++;
        }
      }
    } finally {
      _renderingPages.remove(pageNumber);
    }
  }

  Future<void> _reloadAnnotationsAndBookmarks() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final repo = ref.read(libraryRepoProvider);
    final bms = await repo.listBookmarks(user.id, widget.document.id);
    final anns = await repo.listAnnotations(user.id, widget.document.id);
    if (mounted) {
      setState(() {
        _bookmarks = bms;
        _annotations = anns;
      });
    }
  }

  void _goToPage(int page) {
    final target = page.clamp(1, _totalPages);
    setState(() => _currentPage = target);
    _preloadPage(target);
    ref.read(libraryRepoProvider).markOpened(widget.document, target);
    if (_viewMode == ReaderViewMode.continuous &&
        _scrollController.hasClients) {
      final pageContext = _pageKeys[target]?.currentContext;
      if (pageContext != null) {
        Scrollable.ensureVisible(
          pageContext,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: 0.05,
        );
      } else {
        final ratio = (target - 1) / math.max(1, _totalPages - 1);
        final maxScroll = _scrollController.position.maxScrollExtent;
        _scrollController
            .animateTo(
              maxScroll * ratio,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            )
            .whenComplete(() {
              final context = _pageKeys[target]?.currentContext;
              if (context != null && context.mounted) {
                Scrollable.ensureVisible(
                  context,
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                  alignment: 0.05,
                );
              }
            });
      }
    }
  }

  void _setZoom(double factor) {
    final next = factor.clamp(0.6, 3.0);
    setState(() => _zoomFactor = next);
    _zoomController.value = Matrix4.diagonal3Values(next, next, 1.0);
  }

  void _runInPdfSearch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() {
        _searchMatches = const [];
        _activeMatchIdx = 0;
      });
      return;
    }
    final hits = <({int pageNumber, String snippet})>[];
    for (int i = 0; i < _pageTexts.length; i++) {
      final text = _pageTexts[i];
      final normalizedText = text.toLowerCase();
      var idx = normalizedText.indexOf(q);
      while (idx != -1) {
        final start = math.max(0, idx - 30);
        final end = math.min(text.length, idx + q.length + 50);
        hits.add((
          pageNumber: i + 1,
          snippet: text.substring(start, end).replaceAll('\n', ' '),
        ));
        idx = normalizedText.indexOf(q, idx + q.length);
      }
    }
    setState(() {
      _searchMatches = hits;
      _activeMatchIdx = 0;
    });
    if (hits.isNotEmpty) _goToPage(hits.first.pageNumber);
  }

  Future<void> _saveAs() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;
    try {
      final saved = await FilePicker.saveFile(
        fileName: widget.document.fileName,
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
        ).showSnackBar(SnackBar(content: Text('Could not save PDF: $error')));
      }
    }
  }

  Future<void> _undoAnnotationAction({required bool redo}) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final repo = ref.read(libraryRepoProvider);
    final changed = redo
        ? await repo.redoAnnotation(user.id, widget.document.id)
        : await repo.undoAnnotation(user.id, widget.document.id);
    if (changed) await _reloadAnnotationsAndBookmarks();
  }

  Future<void> _eraseAt(int pageIndex, Offset position) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    AnnotationModel? closest;
    var closestDistance = double.infinity;
    for (final annotation in _annotations.where(
      (item) => item.pageNumber == pageIndex,
    )) {
      final bounds = annotation.decodedBounds;
      var hit = false;
      var distance = double.infinity;
      if (bounds != null) {
        final x = bounds['x'] ?? 0;
        final y = bounds['y'] ?? 0;
        final width = bounds['w'] ?? 0;
        final height = bounds['h'] ?? 0;
        hit =
            position.dx >= x - 0.025 &&
            position.dx <= x + width + 0.025 &&
            position.dy >= y - 0.025 &&
            position.dy <= y + height + 0.025;
        distance = math.sqrt(
          math.pow(position.dx - (x + width / 2), 2) +
              math.pow(position.dy - (y + height / 2), 2),
        );
      }
      if (!hit && annotation.decodedPoints.isNotEmpty) {
        for (final point in annotation.decodedPoints) {
          final dx = position.dx - point['x']!;
          final dy = position.dy - point['y']!;
          final nextDistance = math.sqrt(dx * dx + dy * dy);
          if (nextDistance < distance) distance = nextDistance;
        }
        hit = distance <= 0.035;
      }
      if (hit && distance < closestDistance) {
        closest = annotation;
        closestDistance = distance;
      }
    }
    if (closest != null) {
      await ref.read(libraryRepoProvider).deleteAnnotation(user.id, closest.id);
      await _reloadAnnotationsAndBookmarks();
    }
  }

  Future<void> _addBookmark() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final titleCtrl = TextEditingController(text: 'Page $_currentPage');
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bookmark Page $_currentPage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Bookmark title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Optional note'),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await ref
          .read(libraryRepoProvider)
          .addBookmark(
            userId: user.id,
            documentId: widget.document.id,
            pageNumber: _currentPage,
            title: titleCtrl.text.trim(),
            note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
          );
      await _reloadAnnotationsAndBookmarks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bookmarked page $_currentPage')),
        );
      }
    }
  }

  Future<void> _addNoteDialog({
    int? pageIndex,
    Offset? normPos,
    AnnotationModel? existing,
  }) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final ctrl = TextEditingController(text: existing?.content ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null
              ? 'Add Note on Page ${(pageIndex ?? (_currentPage - 1)) + 1}'
              : 'Edit Note',
        ),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Note / Comment'),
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
      final bounds =
          existing?.boundsJson ??
          jsonEncode({
            'x': normPos?.dx ?? 0.12,
            'y': normPos?.dy ?? 0.15,
            'w': 0.35,
            'h': 0.08,
          });
      await ref
          .read(libraryRepoProvider)
          .saveAnnotation(
            userId: user.id,
            id: existing?.id,
            documentId: widget.document.id,
            pageNumber: existing?.pageNumber ?? pageIndex ?? (_currentPage - 1),
            type: 'note',
            color: _activeColor.toARGB32(),
            boundsJson: bounds,
            content: ctrl.text.trim(),
            author: user.displayName,
          );
      await _reloadAnnotationsAndBookmarks();
    }
  }

  Future<void> _saveShapeOrDrawing(int pageIndex) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;

    if (_activeTool == AnnotationTool.pen && _activeNormPoints.length >= 2) {
      await ref
          .read(libraryRepoProvider)
          .saveAnnotation(
            userId: user.id,
            documentId: widget.document.id,
            pageNumber: pageIndex,
            type: 'drawing',
            color: _activeColor.toARGB32(),
            strokeWidth: _strokeWidth,
            pointsJson: jsonEncode(
              _activeNormPoints.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
            ),
          );
    } else if (_dragStartNorm != null && _dragEndNorm != null) {
      final x = math.min(_dragStartNorm!.dx, _dragEndNorm!.dx);
      final y = math.min(_dragStartNorm!.dy, _dragEndNorm!.dy);
      final w = (_dragStartNorm!.dx - _dragEndNorm!.dx).abs().clamp(0.02, 1.0);
      final h = (_dragStartNorm!.dy - _dragEndNorm!.dy).abs().clamp(0.015, 1.0);
      final type = switch (_activeTool) {
        AnnotationTool.highlight => 'highlight',
        AnnotationTool.line => 'line',
        AnnotationTool.rect => 'rect',
        AnnotationTool.circle => 'circle',
        _ => 'rect',
      };
      await ref
          .read(libraryRepoProvider)
          .saveAnnotation(
            userId: user.id,
            documentId: widget.document.id,
            pageNumber: pageIndex,
            type: type,
            color: _activeColor.toARGB32(),
            strokeWidth: _strokeWidth,
            boundsJson: jsonEncode({
              'x': x,
              'y': y,
              'w': w,
              'h': h,
              'x1': _dragStartNorm!.dx,
              'y1': _dragStartNorm!.dy,
              'x2': _dragEndNorm!.dx,
              'y2': _dragEndNorm!.dy,
            }),
          );
    }
    await _reloadAnnotationsAndBookmarks();
  }

  Future<void> _confirmDeleteAnnotation(AnnotationModel ann) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Annotation'),
        content: Text('Delete this ${ann.type}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(libraryRepoProvider).deleteAnnotation(user.id, ann.id);
      await _reloadAnnotationsAndBookmarks();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isMobile = MediaQuery.of(context).size.width < 740;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: _nightMode ? const Color(0xFF0B0F19) : cs.surface,
      appBar: _fullscreen
          ? null
          : AppBar(
              title: Text(
                widget.document.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  tooltip: 'Search in PDF',
                  onPressed: () =>
                      setState(() => _showSearchBar = !_showSearchBar),
                  icon: const Icon(Icons.find_in_page_outlined),
                ),
                IconButton(
                  tooltip: 'Bookmark current page',
                  onPressed: _addBookmark,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: _nightMode
                      ? 'Day Reading Mode'
                      : 'Night Reading Mode',
                  onPressed: () => setState(() => _nightMode = !_nightMode),
                  icon: Icon(
                    _nightMode
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                ),
                IconButton(
                  tooltip: 'Fullscreen',
                  onPressed: () => setState(() => _fullscreen = true),
                  icon: const Icon(Icons.fullscreen_rounded),
                ),
                IconButton(
                  tooltip: 'Print / Export PDF',
                  onPressed: _pdfBytes == null
                      ? null
                      : () => Printing.layoutPdf(
                          onLayout: (_) async => _pdfBytes!,
                        ),
                  icon: const Icon(Icons.print_outlined),
                ),
                IconButton(
                  tooltip: 'Save As / Download PDF',
                  onPressed: _pdfBytes == null ? null : _saveAs,
                  icon: const Icon(Icons.save_alt_rounded),
                ),
                IconButton(
                  tooltip: 'Bookmarks, TOC, Text & Annotations',
                  onPressed: () {
                    if (isMobile) {
                      _scaffoldKey.currentState?.openEndDrawer();
                    } else {
                      setState(() => _showSidePanel = !_showSidePanel);
                    }
                  },
                  icon: Icon(
                    _showSidePanel
                        ? Icons.chrome_reader_mode
                        : Icons.chrome_reader_mode_outlined,
                  ),
                ),
              ],
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Text(_loadError!, style: TextStyle(color: cs.error)),
            )
          : Column(
              children: [
                if (!_fullscreen) _buildToolbar(context),
                if (_showSearchBar && !_fullscreen) _buildSearchBar(context),
                Expanded(
                  child: Stack(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _buildReaderViewport(context)),
                          if (_showSidePanel && !isMobile)
                            SizedBox(
                              width: 320,
                              child: _buildSidePanel(context),
                            ),
                        ],
                      ),
                      if (_fullscreen)
                        Positioned(
                          top: 14,
                          right: 14,
                          child: FilledButton.tonalIcon(
                            onPressed: () =>
                                setState(() => _fullscreen = false),
                            icon: const Icon(Icons.fullscreen_exit_rounded),
                            label: const Text('Exit Fullscreen'),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!_fullscreen) _buildBottomBar(context),
              ],
            ),
      endDrawer: isMobile
          ? Drawer(child: SafeArea(child: _buildSidePanel(context)))
          : null,
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            SegmentedButton<ReaderViewMode>(
              segments: const [
                ButtonSegment(
                  value: ReaderViewMode.continuous,
                  label: Text('Scroll'),
                  icon: Icon(Icons.view_day_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ReaderViewMode.singlePage,
                  label: Text('Single'),
                  icon: Icon(Icons.article_outlined, size: 16),
                ),
                ButtonSegment(
                  value: ReaderViewMode.bookSpread,
                  label: Text('Book'),
                  icon: Icon(Icons.menu_book_outlined, size: 16),
                ),
              ],
              selected: {_viewMode},
              onSelectionChanged: (s) => setState(() => _viewMode = s.first),
            ),
            const SizedBox(width: 12),
            _toolButton(
              AnnotationTool.none,
              Icons.pan_tool_alt_outlined,
              'Pan / Zoom',
            ),
            _toolButton(
              AnnotationTool.highlight,
              Icons.border_color_rounded,
              'Highlight',
            ),
            _toolButton(
              AnnotationTool.note,
              Icons.sticky_note_2_outlined,
              'Note',
            ),
            _toolButton(AnnotationTool.pen, Icons.gesture_rounded, 'Draw'),
            _toolButton(AnnotationTool.line, Icons.show_chart_rounded, 'Line'),
            _toolButton(
              AnnotationTool.rect,
              Icons.crop_square_rounded,
              'Rectangle',
            ),
            _toolButton(AnnotationTool.circle, Icons.circle_outlined, 'Circle'),
            _toolButton(AnnotationTool.stamp, Icons.approval_rounded, 'Stamp'),
            _toolButton(
              AnnotationTool.eraser,
              Icons.auto_fix_off_outlined,
              'Erase annotation',
            ),
            IconButton(
              tooltip: 'Undo annotation',
              onPressed: () => _undoAnnotationAction(redo: false),
              icon: const Icon(Icons.undo_rounded, size: 20),
            ),
            IconButton(
              tooltip: 'Redo annotation',
              onPressed: () => _undoAnnotationAction(redo: true),
              icon: const Icon(Icons.redo_rounded, size: 20),
            ),
            if (_activeTool == AnnotationTool.stamp) ...[
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _activeStamp,
                underline: const SizedBox.shrink(),
                items:
                    const [
                          'APPROVED',
                          'CONFIDENTIAL',
                          'DRAFT',
                          'REVIEWED',
                          'URGENT',
                        ]
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _activeStamp = v);
                },
              ),
            ],
            if (_activeTool != AnnotationTool.none) ...[
              const SizedBox(width: 8),
              ...[
                const Color(0xFFFDE047),
                const Color(0xFF4ADE80),
                const Color(0xFFF472B6),
                const Color(0xFF3B82F6),
                const Color(0xFFEF4444),
              ].map(
                (c) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    onTap: () => setState(() => _activeColor = c),
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: c,
                      child: _activeColor == c
                          ? const Icon(
                              Icons.check,
                              size: 13,
                              color: Colors.black87,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 90,
                child: Slider(
                  min: 1.5,
                  max: 8.0,
                  value: _strokeWidth,
                  onChanged: (v) => setState(() => _strokeWidth = v),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toolButton(AnnotationTool tool, IconData icon, String tooltip) {
    final selected = _activeTool == tool;
    return IconButton(
      tooltip: tooltip,
      isSelected: selected,
      style: selected
          ? IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
            )
          : null,
      onPressed: () => setState(() => _activeTool = tool),
      icon: Icon(icon, size: 20),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search text inside PDF...',
                isDense: true,
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
              onSubmitted: _runInPdfSearch,
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => _runInPdfSearch(_searchCtrl.text),
            child: const Text('Find'),
          ),
          const SizedBox(width: 8),
          Text(
            _searchMatches.isEmpty
                ? '0 matches'
                : '${_activeMatchIdx + 1} / ${_searchMatches.length} matches',
          ),
          IconButton(
            onPressed: _searchMatches.isEmpty
                ? null
                : () {
                    setState(
                      () => _activeMatchIdx =
                          (_activeMatchIdx - 1 + _searchMatches.length) %
                          _searchMatches.length,
                    );
                    _goToPage(_searchMatches[_activeMatchIdx].pageNumber);
                  },
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
          ),
          IconButton(
            onPressed: _searchMatches.isEmpty
                ? null
                : () {
                    setState(
                      () => _activeMatchIdx =
                          (_activeMatchIdx + 1) % _searchMatches.length,
                    );
                    _goToPage(_searchMatches[_activeMatchIdx].pageNumber);
                  },
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
          IconButton(
            onPressed: () => setState(() {
              _showSearchBar = false;
              _searchMatches = const [];
            }),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildReaderViewport(BuildContext context) {
    return Container(
      color: _nightMode ? const Color(0xFF0B0F19) : const Color(0xFFE2E8F0),
      child: InteractiveViewer(
        transformationController: _zoomController,
        panEnabled: _activeTool == AnnotationTool.none,
        scaleEnabled: _activeTool == AnnotationTool.none,
        minScale: 0.6,
        maxScale: 3.5,
        child: switch (_viewMode) {
          ReaderViewMode.singlePage => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildPageCanvas(_currentPage),
            ),
          ),
          ReaderViewMode.bookSpread => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(child: _buildPageCanvas(_currentPage)),
                  if (_currentPage + 1 <= _totalPages) ...[
                    const SizedBox(width: 14),
                    Flexible(child: _buildPageCanvas(_currentPage + 1)),
                  ],
                ],
              ),
            ),
          ),
          ReaderViewMode.continuous => ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            itemCount: _totalPages,
            itemBuilder: (_, idx) {
              final pageNumber = idx + 1;
              final key = _pageKeys.putIfAbsent(pageNumber, GlobalKey.new);
              return Center(
                key: key,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildPageCanvas(pageNumber),
                ),
              );
            },
          ),
        },
      ),
    );
  }

  Widget _buildPageCanvas(int pageNumber) {
    if (!_pageCache.containsKey(pageNumber) &&
        !_renderingPages.contains(pageNumber)) {
      Future.microtask(() => _preloadPage(pageNumber));
    }
    final cached = _pageCache[pageNumber];
    final pageIndex = pageNumber - 1;
    final pageAnns = _annotations
        .where((a) => a.pageNumber == pageIndex)
        .toList();

    final maxW =
        MediaQuery.of(context).size.width *
        (_viewMode == ReaderViewMode.bookSpread ? 0.42 : 0.85);
    final displayW = math.min(760.0, maxW).clamp(240.0, 760.0);
    final aspect = cached != null && cached.width > 0
        ? (cached.height / cached.width)
        : 1.414;
    final displayH = displayW * aspect;

    Widget pageContent = cached != null
        ? Image.memory(
            cached.bytes,
            width: displayW,
            height: displayH,
            fit: BoxFit.fill,
          )
        : Container(
            width: displayW,
            height: displayH,
            color: Colors.white,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(strokeWidth: 2),
                  const SizedBox(height: 8),
                  Text(
                    'Rendering Page $pageNumber...',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
          );

    if (_nightMode) {
      pageContent = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -1,
          0,
          0,
          0,
          255,
          0,
          -1,
          0,
          0,
          255,
          0,
          0,
          -1,
          0,
          255,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: pageContent,
      );
    }

    return Container(
      width: displayW,
      height: displayH,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          pageContent,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _AnnotationsPainter(annotations: pageAnns),
              ),
            ),
          ),
          ...pageAnns.where((a) => a.type == 'note' || a.type == 'stamp').map((
            ann,
          ) {
            final b = ann.decodedBounds;
            final left = ((b?['x'] ?? 0.1) * displayW).clamp(
              4.0,
              displayW - 90,
            );
            final top = ((b?['y'] ?? 0.1) * displayH).clamp(4.0, displayH - 36);
            if (ann.type == 'stamp') {
              return Positioned(
                left: left,
                top: top,
                child: GestureDetector(
                  onLongPress: () => _confirmDeleteAnnotation(ann),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: Color(ann.color), width: 2),
                      borderRadius: BorderRadius.circular(4),
                      color: Color(ann.color).withValues(alpha: 0.12),
                    ),
                    child: Text(
                      ann.content ?? 'STAMP',
                      style: TextStyle(
                        color: Color(ann.color),
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              );
            }
            return Positioned(
              left: left,
              top: top,
              child: Tooltip(
                message: ann.content ?? '',
                child: GestureDetector(
                  onTap: () => _addNoteDialog(existing: ann),
                  onLongPress: () => _confirmDeleteAnnotation(ann),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Color(ann.color),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.sticky_note_2_rounded,
                      size: 16,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
            );
          }),
          if (_searchMatches.any((match) => match.pageNumber == pageNumber))
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE082).withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFF9A825)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      'Search match • ${_searchMatches.where((match) => match.pageNumber == pageNumber).length} on this page',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_activeTool != AnnotationTool.none)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) async {
                  final norm = Offset(
                    (details.localPosition.dx / displayW).clamp(0.0, 1.0),
                    (details.localPosition.dy / displayH).clamp(0.0, 1.0),
                  );
                  if (_activeTool == AnnotationTool.eraser) {
                    await _eraseAt(pageIndex, norm);
                  } else if (_activeTool == AnnotationTool.note) {
                    await _addNoteDialog(pageIndex: pageIndex, normPos: norm);
                  } else if (_activeTool == AnnotationTool.stamp) {
                    final user = ref.read(authProvider).user;
                    if (user == null) return;
                    await ref
                        .read(libraryRepoProvider)
                        .saveAnnotation(
                          userId: user.id,
                          documentId: widget.document.id,
                          pageNumber: pageIndex,
                          type: 'stamp',
                          color: _activeColor.toARGB32(),
                          boundsJson: jsonEncode({
                            'x': norm.dx,
                            'y': norm.dy,
                            'w': 0.25,
                            'h': 0.06,
                          }),
                          content: _activeStamp,
                        );
                    await _reloadAnnotationsAndBookmarks();
                  }
                },
                onPanStart: (details) {
                  if (_activeTool == AnnotationTool.note ||
                      _activeTool == AnnotationTool.stamp ||
                      _activeTool == AnnotationTool.eraser) {
                    return;
                  }
                  final norm = Offset(
                    (details.localPosition.dx / displayW).clamp(0.0, 1.0),
                    (details.localPosition.dy / displayH).clamp(0.0, 1.0),
                  );
                  setState(() {
                    _drawingPageIndex = pageIndex;
                    _activeNormPoints
                      ..clear()
                      ..add(norm);
                    _dragStartNorm = norm;
                    _dragEndNorm = norm;
                  });
                },
                onPanUpdate: (details) {
                  if (_drawingPageIndex != pageIndex) return;
                  final norm = Offset(
                    (details.localPosition.dx / displayW).clamp(0.0, 1.0),
                    (details.localPosition.dy / displayH).clamp(0.0, 1.0),
                  );
                  setState(() {
                    if (_activeTool == AnnotationTool.pen) {
                      _activeNormPoints.add(norm);
                    } else {
                      _dragEndNorm = norm;
                    }
                  });
                },
                onPanEnd: (_) async {
                  if (_drawingPageIndex != pageIndex) return;
                  await _saveShapeOrDrawing(pageIndex);
                  if (mounted) {
                    setState(() {
                      _drawingPageIndex = null;
                      _activeNormPoints.clear();
                      _dragStartNorm = null;
                      _dragEndNorm = null;
                    });
                  }
                },
                child: _drawingPageIndex == pageIndex
                    ? CustomPaint(
                        painter: _LiveStrokePainter(
                          tool: _activeTool,
                          color: _activeColor,
                          strokeWidth: _strokeWidth,
                          points: _activeNormPoints,
                          start: _dragStartNorm,
                          end: _dragEndNorm,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSidePanel(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final currentText = (_currentPage - 1 < _pageTexts.length)
        ? _pageTexts[_currentPage - 1].trim()
        : '';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(left: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Marks')),
                ButtonSegment(value: 1, label: Text('TOC')),
                ButtonSegment(value: 2, label: Text('Notes')),
                ButtonSegment(value: 3, label: Text('Text')),
              ],
              selected: {_sidePanelTab},
              onSelectionChanged: (s) =>
                  setState(() => _sidePanelTab = s.first),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _sidePanelTab == 0
                ? (_bookmarks.isEmpty
                      ? const Center(child: Text('No bookmarks yet.'))
                      : ListView.builder(
                          itemCount: _bookmarks.length,
                          itemBuilder: (_, i) {
                            final bm = _bookmarks[i];
                            return ListTile(
                              leading: const Icon(Icons.bookmark_rounded),
                              title: Text(bm.title),
                              subtitle: Text(
                                'Page ${bm.pageNumber}${bm.note != null ? ' • ${bm.note}' : ''}',
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                onPressed: user == null
                                    ? null
                                    : () async {
                                        await ref
                                            .read(libraryRepoProvider)
                                            .deleteBookmark(user.id, bm.id);
                                        await _reloadAnnotationsAndBookmarks();
                                      },
                              ),
                              onTap: () => _goToPage(bm.pageNumber),
                            );
                          },
                        ))
                : _sidePanelTab == 1
                ? (_outline.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              'This PDF does not contain an embedded Table of Contents outline.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView(
                          children: _outline
                              .map(
                                (o) => ListTile(
                                  contentPadding: EdgeInsets.only(
                                    left: 16.0 + o.level * 18,
                                    right: 12,
                                  ),
                                  leading: Icon(
                                    o.level == 0
                                        ? Icons.toc_rounded
                                        : Icons
                                              .subdirectory_arrow_right_rounded,
                                    size: 18,
                                  ),
                                  title: Text(
                                    o.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text('Page ${o.pageNumber}'),
                                  onTap: () => _goToPage(o.pageNumber),
                                ),
                              )
                              .toList(),
                        ))
                : _sidePanelTab == 2
                ? (_annotations.isEmpty
                      ? const Center(
                          child: Text('No annotations saved on this PDF.'),
                        )
                      : ListView.builder(
                          itemCount: _annotations.length,
                          itemBuilder: (_, i) {
                            final ann = _annotations[i];
                            return ListTile(
                              leading: CircleAvatar(
                                radius: 10,
                                backgroundColor: Color(ann.color),
                              ),
                              title: Text(
                                '${ann.type.toUpperCase()} (Page ${ann.pageNumber + 1})',
                              ),
                              subtitle: ann.content != null
                                  ? Text(
                                      ann.content!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    )
                                  : null,
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                onPressed: () => _confirmDeleteAnnotation(ann),
                              ),
                              onTap: () => _goToPage(ann.pageNumber + 1),
                            );
                          },
                        ))
                : Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Page $_currentPage Text',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (currentText.isNotEmpty)
                              TextButton.icon(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  await Clipboard.setData(
                                    ClipboardData(text: currentText),
                                  );
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text('Page text copied'),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Copy All'),
                              ),
                          ],
                        ),
                        const Divider(),
                        Expanded(
                          child: SingleChildScrollView(
                            child: currentText.isEmpty
                                ? const Text(
                                    'No selectable embedded text on this page (it may be a scanned PDF image). Use Pro Smart OCR to extract text from scans.',
                                  )
                                : _searchHighlightedText(currentText),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _searchHighlightedText(String text) {
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) return SelectableText(text);
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    var cursor = 0;
    while (cursor < text.length) {
      final match = lowerText.indexOf(lowerQuery, cursor);
      if (match < 0) {
        spans.add(TextSpan(text: text.substring(cursor)));
        break;
      }
      if (match > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match)));
      }
      spans.add(
        TextSpan(
          text: text.substring(match, match + lowerQuery.length),
          style: const TextStyle(
            backgroundColor: Color(0xFFFFE082),
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      cursor = match + lowerQuery.length;
    }
    return SelectableText.rich(
      TextSpan(style: DefaultTextStyle.of(context).style, children: spans),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous Page',
            onPressed: _currentPage > 1
                ? () => _goToPage(_currentPage - 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(
            'Page $_currentPage / $_totalPages',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          IconButton(
            tooltip: 'Next Page',
            onPressed: _currentPage < _totalPages
                ? () => _goToPage(_currentPage + 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Zoom Out',
            onPressed: () => _setZoom(_zoomFactor - 0.2),
            icon: const Icon(Icons.zoom_out_rounded),
          ),
          Text(
            '${(_zoomFactor * 100).round()}%',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          IconButton(
            tooltip: 'Reset Fit',
            onPressed: () => _setZoom(1.0),
            icon: const Icon(Icons.fit_screen_outlined),
          ),
          IconButton(
            tooltip: 'Zoom In',
            onPressed: () => _setZoom(_zoomFactor + 0.2),
            icon: const Icon(Icons.zoom_in_rounded),
          ),
        ],
      ),
    );
  }
}

class _AnnotationsPainter extends CustomPainter {
  _AnnotationsPainter({required this.annotations});
  final List<AnnotationModel> annotations;

  @override
  void paint(Canvas canvas, Size size) {
    for (final ann in annotations) {
      if (ann.type == 'note' || ann.type == 'stamp') continue;
      final color = Color(ann.color);
      if (ann.type == 'drawing') {
        final pts = ann.decodedPoints;
        if (pts.length < 2) continue;
        final paint = Paint()
          ..color = color
          ..strokeWidth = ann.strokeWidth
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        final path = Path()
          ..moveTo(pts.first['x']! * size.width, pts.first['y']! * size.height);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i]['x']! * size.width, pts[i]['y']! * size.height);
        }
        canvas.drawPath(path, paint);
      } else {
        final b = ann.decodedBounds;
        if (b == null) continue;
        final rect = Rect.fromLTWH(
          (b['x'] ?? 0) * size.width,
          (b['y'] ?? 0) * size.height,
          (b['w'] ?? 0.1) * size.width,
          (b['h'] ?? 0.05) * size.height,
        );
        if (ann.type == 'highlight') {
          canvas.drawRect(rect, Paint()..color = color.withValues(alpha: 0.36));
        } else if (ann.type == 'line') {
          canvas.drawLine(
            Offset(
              (b['x1'] ?? b['x'] ?? 0) * size.width,
              (b['y1'] ?? b['y'] ?? 0) * size.height,
            ),
            Offset(
              (b['x2'] ?? ((b['x'] ?? 0) + (b['w'] ?? 0.1))) * size.width,
              (b['y2'] ?? ((b['y'] ?? 0) + (b['h'] ?? 0.05))) * size.height,
            ),
            Paint()
              ..color = color
              ..strokeWidth = ann.strokeWidth
              ..strokeCap = StrokeCap.round,
          );
        } else if (ann.type == 'circle') {
          canvas.drawOval(
            rect,
            Paint()
              ..color = color
              ..strokeWidth = ann.strokeWidth
              ..style = PaintingStyle.stroke,
          );
        } else {
          canvas.drawRect(
            rect,
            Paint()
              ..color = color
              ..strokeWidth = ann.strokeWidth
              ..style = PaintingStyle.stroke,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnnotationsPainter oldDelegate) =>
      oldDelegate.annotations != annotations;
}

class _LiveStrokePainter extends CustomPainter {
  _LiveStrokePainter({
    required this.tool,
    required this.color,
    required this.strokeWidth,
    required this.points,
    this.start,
    this.end,
  });

  final AnnotationTool tool;
  final Color color;
  final double strokeWidth;
  final List<Offset> points;
  final Offset? start;
  final Offset? end;

  @override
  void paint(Canvas canvas, Size size) {
    if (tool == AnnotationTool.pen && points.length >= 2) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(points.first.dx * size.width, points.first.dy * size.height);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx * size.width, points[i].dy * size.height);
      }
      canvas.drawPath(path, paint);
      return;
    }
    if (start == null || end == null) return;
    final s = Offset(start!.dx * size.width, start!.dy * size.height);
    final e = Offset(end!.dx * size.width, end!.dy * size.height);
    final rect = Rect.fromPoints(s, e);
    if (tool == AnnotationTool.highlight) {
      canvas.drawRect(rect, Paint()..color = color.withValues(alpha: 0.36));
    } else if (tool == AnnotationTool.line) {
      canvas.drawLine(
        s,
        e,
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth,
      );
    } else if (tool == AnnotationTool.circle) {
      canvas.drawOval(
        rect,
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke,
      );
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiveStrokePainter oldDelegate) => true;
}
