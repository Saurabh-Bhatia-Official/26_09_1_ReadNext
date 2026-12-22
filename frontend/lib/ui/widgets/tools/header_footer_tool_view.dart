import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/pdf_engine_service.dart';
import '../../../services/file_service.dart';
import 'tool_common.dart';

class HeaderFooterToolView extends ConsumerStatefulWidget {
  const HeaderFooterToolView({super.key});

  @override
  ConsumerState<HeaderFooterToolView> createState() =>
      _HeaderFooterToolViewState();
}

class _HeaderFooterToolViewState extends ConsumerState<HeaderFooterToolView> {
  static const _positions = <String, String>{
    'top-left': 'Top left',
    'top-center': 'Top center',
    'top-right': 'Top right',
    'bottom-left': 'Bottom left',
    'bottom-center': 'Bottom center',
    'bottom-right': 'Bottom right',
  };

  final _engine = PdfEngineService();
  final _headerController = TextEditingController();
  final _footerController = TextEditingController();
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  bool _includePageNumbers = true;
  String _position = 'bottom-right';
  bool _busy = false;
  double _progress = 0;

  @override
  void dispose() {
    _headerController.dispose();
    _footerController.dispose();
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
    final header = _headerController.text.trim();
    final footer = _footerController.text.trim();
    if (header.isEmpty && footer.isEmpty && !_includePageNumbers) {
      showToolSnack(
        context,
        'Add header text, footer text or enable page numbers first.',
        isError: true,
      );
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0.1;
    });
    try {
      final result = await _engine.addPageNumbersAndHeaderFooter(
        bytes,
        headerText: header.isEmpty ? null : header,
        footerText: footer.isEmpty ? null : footer,
        includePageNumbers: _includePageNumbers,
        numberPosition: _position,
      );
      if (!mounted) return;
      setState(() => _progress = 1.0);
      final pages = readPdfPageCount(result);
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: result,
        fileName:
            '${_baseName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_HeaderFooter.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Header, Footer & Page Numbers',
        title: 'Added header/footer to ${FileService.getFileName(_path!)}',
        detail:
            '${header.isNotEmpty ? 'Header "$header" · ' : ''}'
            '${footer.isNotEmpty ? 'Footer "$footer" · ' : ''}'
            '${_includePageNumbers ? 'Page numbers at ${_positions[_position]} · ' : ''}'
            '$pages page(s)',
      );
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Failed to add header/footer: $e', isError: true);
      }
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
    final theme = Theme.of(context);
    return ToolScaffold(
      title: 'Page Numbers & Header Footer',
      subtitle:
          'Stamp custom header and footer text with automatic page numbers in any of six positions.',
      icon: Icons.pin_outlined,
      accent: const Color(0xFF455A64),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to add headers, footers and numbers',
          buttonLabel: 'Select PDF',
          icon: Icons.pin_outlined,
          accent: const Color(0xFF455A64),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Header & footer text',
            icon: Icons.text_fields_rounded,
            child: Column(
              children: [
                TextField(
                  controller: _headerController,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Header text (optional)',
                    hintText: 'e.g. Project Proposal · Confidential',
                    prefixIcon: Icon(Icons.vertical_align_top_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _footerController,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Footer text (optional)',
                    hintText: 'e.g. ReadNext Labs · 2026',
                    prefixIcon: Icon(Icons.vertical_align_bottom_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Page numbers',
            icon: Icons.format_list_numbered_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Include page numbers (Page X of Y)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: _includePageNumbers,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _includePageNumbers = v),
                ),
                if (_includePageNumbers) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Number position',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in _positions.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _position == entry.key,
                          onSelected: _busy
                              ? null
                              : (_) => setState(() => _position = entry.key),
                        ),
                    ],
                  ),
                ],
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
            icon: Icons.pin_outlined,
            color: const Color(0xFF455A64),
            label: 'Apply & Save PDF',
            busy: _busy,
            onPressed: _apply,
          ),
        ],
      ],
    );
  }
}

String _baseName(String path) {
  final normalized = path.replaceAll('\\', '/');
  final index = normalized.lastIndexOf('/');
  return index == -1 ? normalized : normalized.substring(index + 1);
}
