import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/pdf_engine_service.dart';
import '../../../services/file_service.dart';
import '../../../services/pdf/pdf_compressor_service.dart';
import 'tool_common.dart';

class RepairToolView extends ConsumerStatefulWidget {
  const RepairToolView({super.key});

  @override
  ConsumerState<RepairToolView> createState() => _RepairToolViewState();
}

class _RepairToolViewState extends ConsumerState<RepairToolView> {
  final _engine = PdfEngineService();
  String? _path;
  Uint8List? _bytes;
  int _inputPages = 0;
  bool _busy = false;
  ({bool repaired, int pagesRecovered, String message, Uint8List? bytes})?
  _result;

  Future<void> _pickPdf() async {
    try {
      final picked = await FileService.pickPdfFileWithData();
      if (picked == null) return;
      final bytes = picked.bytes;
      if (bytes.isEmpty) {
        throw const FormatException('The selected file is empty.');
      }
      if (!mounted) return;
      setState(() {
        _path = picked.path ?? picked.name;
        _bytes = bytes;
        _inputPages = readPdfPageCount(bytes);
        _result = null;
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open file: $e', isError: true);
      }
    }
  }

  Future<void> _repair() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      var result = await _engine.repairPdf(bytes);
      if (!result.repaired || result.bytes == null || result.bytes!.isEmpty) {
        final fallback = await PdfCompressorService.repairPdf(
          damagedBytes: bytes,
        );
        final pages = readPdfPageCount(fallback);
        result = (
          repaired: pages > 0,
          pagesRecovered: pages,
          message:
              'PDF reconstructed via deep page recovery ($pages page(s) recovered).',
          bytes: fallback,
        );
      }
      if (!mounted) return;
      setState(() => _result = result);
      if (result.bytes != null && result.bytes!.isNotEmpty) {
        await saveToolOutput(
          ref: ref,
          context: context,
          bytes: result.bytes!,
          fileName:
              '${FileService.getFileName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_Repaired.pdf',
          extension: 'pdf',
          mimeType: 'application/pdf',
          operation: 'Repair PDF',
          title: 'Repaired ${FileService.getFileName(_path!)}',
          detail: result.message,
        );
      } else {
        showToolSnack(
          context,
          result.message.isEmpty ? 'PDF could not be repaired.' : result.message,
          isError: !result.repaired,
        );
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Repair failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;
    return ToolScaffold(
      title: 'Repair PDF',
      subtitle:
          'Recover damaged or corrupted PDFs by rebuilding them page by page into a clean, valid document.',
      icon: Icons.build_circle_outlined,
      accent: const Color(0xFFEA580C),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null
              ? null
              : '${_inputPages > 0 ? '$_inputPages page(s) detected' : 'Structure unreadable — repair can still rebuild it'} · $_path',
          placeholder: 'Choose a damaged or corrupted PDF to repair',
          buttonLabel: 'Select PDF',
          icon: Icons.build_circle_outlined,
          accent: const Color(0xFFEA580C),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          const ToolInfoBanner(
            text:
                'Repair attempts to rebuild each recoverable page. The original file is never modified — the repaired copy is saved separately.',
            icon: Icons.health_and_safety_outlined,
            color: Color(0xFFEA580C),
          ),
          ToolPrimaryButton(
            icon: Icons.healing_rounded,
            color: const Color(0xFFEA580C),
            label: 'Repair PDF',
            busy: _busy,
            onPressed: _repair,
          ),
          if (result != null) ...[
            const SizedBox(height: 14),
            ToolSectionCard(
              title: result.repaired ? 'Repair successful' : 'Repair report',
              icon: result.repaired
                  ? Icons.verified_rounded
                  : Icons.report_problem_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.message,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.layers_outlined, size: 16),
                        label: Text(
                          '${result.pagesRecovered} page(s) recovered',
                        ),
                      ),
                      Chip(
                        avatar: Icon(
                          result.repaired
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 16,
                          color: result.repaired
                              ? const Color(0xFF059669)
                              : Colors.red,
                        ),
                        label: Text(result.repaired ? 'Valid output' : 'Partial'),
                      ),
                    ],
                  ),
                  if (result.bytes == null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Tip: If the file is password protected, unlock it first with Security → Unlock Protected PDF, then try again.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.65,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}
