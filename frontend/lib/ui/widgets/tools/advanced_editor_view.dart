import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/pdf_engine_service.dart';
import '../../../services/file_service.dart';
import 'tool_common.dart';

class AdvancedEditorView extends ConsumerStatefulWidget {
  const AdvancedEditorView({super.key});

  @override
  ConsumerState<AdvancedEditorView> createState() => _AdvancedEditorViewState();
}

class _AdvancedEditorViewState extends ConsumerState<AdvancedEditorView> {
  final _engine = PdfEngineService();
  final _pageController = TextEditingController(text: '1');
  final _textController = TextEditingController();
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  Uint8List? _overlayImageBytes;
  String? _overlayImageName;
  double _xRatio = 0.12;
  double _yRatio = 0.18;
  double _fontSize = 14;
  bool _busy = false;

  @override
  void dispose() {
    _pageController.dispose();
    _textController.dispose();
    super.dispose();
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
        _pageController.text = '1';
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  Future<void> _pickOverlayImage() async {
    final picked = await FileService.pickSingleImageFileWithData();
    if (picked == null || !mounted) return;
    setState(() {
      _overlayImageBytes = picked.bytes;
      _overlayImageName = picked.name;
    });
  }

  Future<void> _apply() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final page = int.tryParse(_pageController.text.trim());
    if (page == null || page < 1 || page > _pageCount) {
      showToolSnack(
        context,
        'Enter a page number between 1 and $_pageCount.',
        isError: true,
      );
      return;
    }
    final text = _textController.text.trim();
    if (text.isEmpty && _overlayImageBytes == null) {
      showToolSnack(
        context,
        'Enter text or add an image overlay to place on the page.',
        isError: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _engine.applyAdvancedTextEdit(
        bytes,
        pageNumber: page,
        text: text,
        imageBytes: _overlayImageBytes,
        xRatio: _xRatio,
        yRatio: _yRatio,
        fontSize: _fontSize,
      );
      if (!mounted) return;
      setState(() => _bytes = result);
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: result,
        fileName:
            '${FileService.getFileName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_Edited.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Advanced PDF Editor',
        title: 'Edited page $page of ${FileService.getFileName(_path!)}',
        detail:
            '${text.isNotEmpty ? '"$text" ' : ''}'
            '${_overlayImageName != null ? '+ image ($_overlayImageName) ' : ''}'
            'at ${(_xRatio * 100).round()}% / ${(_yRatio * 100).round()}% · ${_fontSize.round()} pt',
      );
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Text edit failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: 'Advanced PDF Editor',
      subtitle:
          'Overlay editable text blocks at precise positions with custom font sizes — flatten edits directly into the PDF.',
      icon: Icons.edit_document,
      accent: const Color(0xFF7C3AED),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to edit',
          buttonLabel: 'Select PDF',
          icon: Icons.edit_document,
          accent: const Color(0xFF7C3AED),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Text block',
            icon: Icons.text_fields_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('advanced_editor_text'),
                  controller: _textController,
                  enabled: !_busy,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Text to place',
                    hintText: 'e.g. Reviewed & approved · 21 Dec 2026',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pageController,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Page number',
                    helperText: 'Pages 1–$_pageCount',
                    prefixIcon: const Icon(Icons.tag_rounded),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickOverlayImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                      label: Text(
                        _overlayImageName == null
                            ? 'Add Image Overlay (Optional)'
                            : 'Image: $_overlayImageName',
                      ),
                    ),
                    if (_overlayImageBytes != null)
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _overlayImageBytes = null;
                          _overlayImageName = null;
                        }),
                        icon: const Icon(Icons.clear, size: 16),
                        label: const Text('Remove Image'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Position & typography',
            icon: Icons.tune_rounded,
            child: Column(
              children: [
                ToolSliderField(
                  label: 'Horizontal position',
                  value: _xRatio,
                  min: 0.02,
                  max: 0.8,
                  divisions: 39,
                  valueLabel: '${(_xRatio * 100).round()}% from left',
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _xRatio = v),
                ),
                ToolSliderField(
                  label: 'Vertical position',
                  value: _yRatio,
                  min: 0.02,
                  max: 0.88,
                  divisions: 43,
                  valueLabel: '${(_yRatio * 100).round()}% from top',
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _yRatio = v),
                ),
                ToolSliderField(
                  label: 'Font size',
                  value: _fontSize,
                  min: 8,
                  max: 48,
                  divisions: 40,
                  valueLabel: '${_fontSize.round()} pt',
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _fontSize = v),
                ),
              ],
            ),
          ),
          ToolPrimaryButton(
            icon: Icons.edit_document,
            color: const Color(0xFF7C3AED),
            label: 'Apply Text Edit & Save As…',
            busy: _busy,
            onPressed: _apply,
          ),
        ],
      ],
    );
  }
}
