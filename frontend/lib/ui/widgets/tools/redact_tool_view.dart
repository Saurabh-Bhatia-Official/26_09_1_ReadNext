import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/pdf_engine_service.dart';
import '../../../services/file_service.dart';
import 'tool_common.dart';

class _RedactBox {
  int page;
  double x = 0.15;
  double y;
  double w = 0.32;
  double h = 0.08;
  _RedactBox({this.page = 1, this.y = 0.25});
}

class RedactToolView extends ConsumerStatefulWidget {
  const RedactToolView({super.key});

  @override
  ConsumerState<RedactToolView> createState() => _RedactToolViewState();
}

class _RedactToolViewState extends ConsumerState<RedactToolView> {
  final _engine = PdfEngineService();
  final List<_RedactBox> _boxes = [];
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _boxes.add(_RedactBox());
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
        for (final box in _boxes) {
          box.page = box.page.clamp(1, count);
        }
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  void _addBox() {
    setState(() {
      _boxes.add(
        _RedactBox(
          page: _pageCount > 0 ? (_boxes.length % _pageCount) + 1 : 1,
          y: (0.2 + (_boxes.length * 0.12)) % 0.8,
        ),
      );
    });
  }

  Future<void> _apply() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    if (_boxes.isEmpty) {
      showToolSnack(context, 'Add at least one redaction box.', isError: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _engine.applyPermanentRedactions(
        bytes,
        [
          for (final b in _boxes)
            (
              pageNumber: b.page.clamp(1, _pageCount),
              x: b.x,
              y: b.y,
              w: b.w,
              h: b.h,
            ),
        ],
      );
      if (!mounted) return;
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: result,
        fileName:
            '${FileService.getFileName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_Redacted.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Redact & Secure Pro',
        title: 'Redacted ${_boxes.length} area(s)',
        detail:
            '${FileService.getFileName(_path!)} · boxes: ${_boxes.map((b) => 'p.${b.page}').join(', ')}',
      );
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Redaction failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ToolScaffold(
      title: 'Redact & Secure Pro',
      subtitle:
          'Permanently burn opaque black boxes into page pixels so sensitive content cannot be recovered.',
      icon: Icons.visibility_off_outlined,
      accent: const Color(0xFF111827),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to redact',
          buttonLabel: 'Select PDF',
          icon: Icons.visibility_off_outlined,
          accent: const Color(0xFF111827),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Redaction boxes (${_boxes.length})',
            icon: Icons.crop_square_rounded,
            trailing: TextButton.icon(
              onPressed: _busy ? null : _addBox,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add box'),
            ),
            child: Column(
              children: [
                ToolInfoBanner(
                  text:
                      'Each box is defined as a percentage of the page (0–100%). Boxes are burned into the output permanently — the original file is untouched.',
                  icon: Icons.shield_outlined,
                  color: const Color(0xFF111827),
                ),
                for (int i = 0; i < _boxes.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.dividerColor.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'BOX ${i + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Page ${_boxes[i].page}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            const Spacer(),
                            if (_boxes.length > 1)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Remove box',
                                onPressed: _busy
                                    ? null
                                    : () => setState(() => _boxes.removeAt(i)),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: Colors.red,
                                ),
                              ),
                          ],
                        ),
                        Row(
                          children: [
                            const Text(
                              'Page',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            DropdownButton<int>(
                              value: _boxes[i].page,
                              isDense: true,
                              items: [
                                for (int p = 1; p <= _pageCount; p++)
                                  DropdownMenuItem(
                                    value: p,
                                    child: Text('$p'),
                                  ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (v) {
                                      if (v != null) {
                                        setState(() => _boxes[i].page = v);
                                      }
                                    },
                            ),
                          ],
                        ),
                        _slider(
                          label: 'Left (X)',
                          value: _boxes[i].x,
                          max: 0.9,
                          onChanged: (v) => setState(() => _boxes[i].x = v),
                        ),
                        _slider(
                          label: 'Top (Y)',
                          value: _boxes[i].y,
                          max: 0.9,
                          onChanged: (v) => setState(() => _boxes[i].y = v),
                        ),
                        _slider(
                          label: 'Width',
                          value: _boxes[i].w,
                          max: 0.9,
                          onChanged: (v) => setState(() => _boxes[i].w = v),
                        ),
                        _slider(
                          label: 'Height',
                          value: _boxes[i].h,
                          max: 0.9,
                          onChanged: (v) => setState(() => _boxes[i].h = v),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          ToolPrimaryButton(
            icon: Icons.visibility_off_outlined,
            color: const Color(0xFF111827),
            label: 'Apply Permanent Redactions & Save As…',
            busy: _busy,
            onPressed: _apply,
          ),
        ],
      ],
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return ToolSliderField(
      label: label,
      value: value.clamp(0.02, max).toDouble(),
      min: 0.02,
      max: max,
      divisions: 44,
      valueLabel: '${(value * 100).round()}%',
      onChanged: _busy ? null : onChanged,
    );
  }
}
