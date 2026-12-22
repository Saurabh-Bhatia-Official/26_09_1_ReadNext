import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/pdf_engine_service.dart';
import '../../../services/file_service.dart';
import 'tool_common.dart';

class AdvancedLayoutToolView extends ConsumerStatefulWidget {
  const AdvancedLayoutToolView({super.key});

  @override
  ConsumerState<AdvancedLayoutToolView> createState() =>
      _AdvancedLayoutToolViewState();
}

class _AdvancedLayoutToolViewState extends ConsumerState<AdvancedLayoutToolView> {
  final _engine = PdfEngineService();
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  String _pageSize = 'a4';
  double _margin = 18;
  bool _busy = false;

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
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  Future<void> _apply() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    setState(() => _busy = true);
    try {
      final result = await _engine.exportWithLayoutAndFormValues(
        bytes,
        pageSize: _pageSize,
        margin: _margin,
      );
      if (!mounted) return;
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: result,
        fileName:
            '${FileService.getFileName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_${_pageSize.toUpperCase()}_Layout.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Advanced Convert & Layout',
        title: 'Re-laid out ${FileService.getFileName(_path!)}',
        detail:
            '${_pageSize.toUpperCase()} pages · ${_margin.round()} pt margins · $_pageCount page(s)',
      );
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Layout export failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ToolScaffold(
      title: 'Advanced Convert & Layout',
      subtitle:
          'Re-layout documents on A4, Letter or Legal pages with custom margins, ready for print or archiving.',
      icon: Icons.aspect_ratio_rounded,
      accent: const Color(0xFF9333EA),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to re-layout',
          buttonLabel: 'Select PDF',
          icon: Icons.aspect_ratio_rounded,
          accent: const Color(0xFF9333EA),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Page size & margins',
            icon: Icons.crop_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final size in const [
                      ('a4', 'A4 · 210 × 297 mm'),
                      ('letter', 'Letter · 8.5 × 11 in'),
                      ('legal', 'Legal · 8.5 × 14 in'),
                    ])
                      ChoiceChip(
                        label: Text(size.$2),
                        selected: _pageSize == size.$1,
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _pageSize = size.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                ToolSliderField(
                  label: 'Page margin',
                  value: _margin,
                  min: 0,
                  max: 54,
                  divisions: 18,
                  valueLabel: '${_margin.round()} pt',
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _margin = v),
                ),
                const ToolInfoBanner(
                  text:
                      'Preview tips: 18 pt is a comfortable default margin. Use 0 pt for edge-to-edge content or 36 pt for generous print margins.',
                  icon: Icons.lightbulb_outline_rounded,
                  color: Color(0xFF9333EA),
                ),
              ],
            ),
          ),
          ToolPrimaryButton(
            icon: Icons.aspect_ratio_rounded,
            color: const Color(0xFF9333EA),
            label: 'Re-layout & Save As…',
            busy: _busy,
            onPressed: _apply,
          ),
        ],
      ],
    );
  }
}
