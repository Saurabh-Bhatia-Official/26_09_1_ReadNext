import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/file_service.dart';
import '../../../services/pdf/pdf_organizer_service.dart';
import 'tool_common.dart';

class RotateToolView extends ConsumerStatefulWidget {
  const RotateToolView({super.key});

  @override
  ConsumerState<RotateToolView> createState() => _RotateToolViewState();
}

class _RotateToolViewState extends ConsumerState<RotateToolView> {
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  int _rotation = 90;
  bool _allPages = true;
  String _rangeError = '';
  final TextEditingController _rangeController = TextEditingController(text: '1');
  bool _busy = false;
  double _progress = 0;
  String? _savedPath;
  int? _resultPages;

  @override
  void dispose() {
    _rangeController.dispose();
    super.dispose();
  }

  List<int>? _targetPages() {
    if (_allPages) return null;
    return PdfOrganizerService.parsePageList(
      _rangeController.text,
      _pageCount,
    );
  }

  String? _validateRange() {
    if (_allPages) return null;
    if (_pageCount < 1) return 'Select a PDF first.';
    final pages = _targetPages();
    if (pages == null || pages.isEmpty) {
      return 'Enter valid pages between 1 and $_pageCount (e.g. 1, 3-5).';
    }
    return null;
  }

  Future<void> _pickPdf() async {
    try {
      final picked = await FileService.pickPdfFileWithData();
      if (picked == null) return;
      final bytes = picked.bytes;
      final count = readPdfPageCount(bytes);
      if (count < 1) {
        throw const FormatException('Could not read any pages from this PDF.');
      }
      if (!mounted) return;
      setState(() {
        _path = picked.path ?? picked.name;
        _bytes = bytes;
        _pageCount = count;
        _rangeController.text = '1-$count';
        _savedPath = null;
        _resultPages = null;
        _rangeError = '';
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  Future<void> _rotate() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final error = _validateRange();
    if (error != null) {
      setState(() => _rangeError = error);
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0.05;
      _rangeError = '';
      _savedPath = null;
      _resultPages = null;
    });
    try {
      final rotated = await PdfOrganizerService.rotatePdf(
        bytes: bytes,
        rotationDegrees: _rotation,
        targetPages: _targetPages(),
        onProgress: (p) {
          if (mounted) setState(() => _progress = p.clamp(0.0, 1.0));
        },
      );
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _resultPages = readPdfPageCount(rotated);
      });
      final targets = _targetPages();
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: rotated,
        fileName: 'Rotated_${_rotation}deg.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Rotate PDF',
        title: 'Rotated ${FileService.getFileName(_path ?? 'Document.pdf')}',
        detail:
            '$_rotation° · ${targets == null ? 'all $_pageCount pages' : '${targets.length} page(s)'}',
      );
      if (mounted) {
        setState(() {
          _savedPath = 'Rotated_${_rotation}deg.pdf';
        });
      }
    } catch (e) {
      if (mounted) showToolSnack(context, 'Rotate failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rangeError = _rangeError.isEmpty ? null : _rangeError;
    return ToolScaffold(
      title: 'Rotate PDF',
      subtitle:
          'Rotate all pages or a selected range permanently by 90°, 180° or 270°.',
      icon: Icons.rotate_right_rounded,
      accent: const Color(0xFF00ACC1),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to rotate',
          buttonLabel: 'Select PDF',
          icon: Icons.rotate_right_rounded,
          accent: const Color(0xFF00ACC1),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Rotation angle',
            icon: Icons.rotate_90_degrees_cw_rounded,
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final deg in const [90, 180, 270])
                  ChoiceChip(
                    avatar: Icon(
                      Icons.rotate_right_rounded,
                      size: 16,
                      color: _rotation == deg
                          ? Theme.of(context).colorScheme.onPrimary
                          : const Color(0xFF00ACC1),
                    ),
                    label: Text('$deg° ${deg == 90 ? 'right' : deg == 180 ? 'upside down' : 'left'}'),
                    selected: _rotation == deg,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _rotation = deg),
                  ),
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Pages to rotate',
            icon: Icons.filter_list_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Rotate all pages',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: _allPages,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                          _allPages = v;
                          _rangeError = '';
                        }),
                ),
                if (!_allPages)
                  TextField(
                    controller: _rangeController,
                    enabled: !_busy,
                    onChanged: (_) => setState(() => _rangeError = ''),
                    decoration: InputDecoration(
                      labelText: 'Page range',
                      hintText: 'e.g. 1, 3-5',
                      helperText: 'Valid pages: 1–$_pageCount',
                      errorText: rangeError,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.tag_rounded),
                    ),
                  ),
              ],
            ),
          ),
          if (_busy) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                minHeight: 7,
              ),
            ),
            const SizedBox(height: 10),
          ],
          ToolPrimaryButton(
            icon: Icons.rotate_right_rounded,
            color: const Color(0xFF00ACC1),
            label: 'Rotate $_rotation° and Save As…',
            busy: _busy,
            onPressed: _rotate,
          ),
          if (_savedPath != null) ...[
            const SizedBox(height: 12),
            ToolInfoBanner(
              text:
                  'Rotation complete — ${_resultPages ?? _pageCount} page(s) ready. Use “Open in Viewer” from the saved file or rotate again.',
              icon: Icons.check_circle_outline_rounded,
              color: const Color(0xFF10B981),
            ),
          ],
        ],
      ],
    );
  }
}
