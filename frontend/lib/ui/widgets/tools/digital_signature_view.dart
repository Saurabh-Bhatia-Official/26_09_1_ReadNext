import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/models/annotation_model.dart';
import '../../../services/file_service.dart';
import '../../../state/backend_providers.dart';
import '../dialogs/signature_pad_dialog.dart';
import 'tool_common.dart';

/// Renders freehand signature points into a transparent PNG for stamping.
Future<Uint8List?> renderSignaturePointsToPng(List<DrawingPoint> points) async {
  if (points.isEmpty) return null;
  double minX = points.first.x, maxX = points.first.x;
  double minY = points.first.y, maxY = points.first.y;
  for (final p in points) {
    minX = math.min(minX, p.x);
    maxX = math.max(maxX, p.x);
    minY = math.min(minY, p.y);
    maxY = math.max(maxY, p.y);
  }
  const outW = 420.0;
  const outH = 150.0;
  const pad = 14.0;
  final spanX = math.max(maxX - minX, 1.0);
  final spanY = math.max(maxY - minY, 1.0);
  final scale = math.min((outW - pad * 2) / spanX, (outH - pad * 2) / spanY);
  final usedW = spanX * scale;
  final usedH = spanY * scale;
  final offsetX = pad + ((outW - pad * 2) - usedW) / 2;
  final offsetY = pad + ((outH - pad * 2) - usedH) / 2;
  Offset mapPoint(DrawingPoint p) => Offset(
    offsetX + (p.x - minX) * scale,
    offsetY + (p.y - minY) * scale,
  );

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()
    ..color = const Color(0xFF0D47A1)
    ..strokeWidth = 3.2
    ..strokeCap = ui.StrokeCap.round
    ..strokeJoin = ui.StrokeJoin.round
    ..style = ui.PaintingStyle.stroke;

  if (points.length == 1) {
    canvas.drawCircle(mapPoint(points.first), 2.4, paint..style = ui.PaintingStyle.fill);
  } else {
    final path = ui.Path()..moveTo(mapPoint(points.first).dx, mapPoint(points.first).dy);
    for (int i = 1; i < points.length; i++) {
      final o = mapPoint(points[i]);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, paint);
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(outW.toInt(), outH.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data?.buffer.asUint8List();
}

class DigitalSignatureView extends ConsumerStatefulWidget {
  const DigitalSignatureView({super.key});

  @override
  ConsumerState<DigitalSignatureView> createState() =>
      _DigitalSignatureViewState();
}

class _DigitalSignatureViewState extends ConsumerState<DigitalSignatureView> {
  final _signerController = TextEditingController();
  final _reasonController = TextEditingController(text: 'Approved');
  final _pageController = TextEditingController(text: '1');
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  Uint8List? _signaturePng;
  bool _busy = false;
  List<Map<String, dynamic>>? _verifiedSignatures;

  @override
  void dispose() {
    _signerController.dispose();
    _reasonController.dispose();
    _pageController.dispose();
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
        _verifiedSignatures = null;
      });
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Could not open PDF: $e', isError: true);
      }
    }
  }

  Future<void> _drawSignature() async {
    final points = await SignaturePadDialog.show(context);
    if (points == null || points.isEmpty) return;
    final png = await renderSignaturePointsToPng(points);
    if (!mounted) return;
    if (png == null || png.isEmpty) {
      showToolSnack(context, 'Could not capture the signature.', isError: true);
      return;
    }
    setState(() => _signaturePng = png);
  }

  Future<void> _uploadSignature() async {
    final picked = await FileService.pickSingleImageFileWithData();
    if (picked == null || !mounted) return;
    setState(() => _signaturePng = picked.bytes);
  }

  Future<void> _verifyCurrentPdf([Uint8List? overrideBytes]) async {
    final bytes = overrideBytes ?? _bytes;
    if (bytes == null) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(pdfEngineProvider).verifyDigitalSignatures(
            pdfBytes: bytes,
            fileName: FileService.getFileName(_path ?? 'Document.pdf'),
          );
      final data = res['data'] as Map<String, dynamic>? ?? const {};
      final list = (data['signatures'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() => _verifiedSignatures = list);
      if (list.isEmpty) {
        showToolSnack(context, 'No digital signatures found in this PDF.');
      }
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Verification failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sign() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final signer = _signerController.text.trim();
    if (signer.isEmpty) {
      showToolSnack(context, 'Enter the signer name.', isError: true);
      return;
    }
    final page = int.tryParse(_pageController.text.trim());
    if (page == null || page < 1 || page > _pageCount) {
      showToolSnack(
        context,
        'Enter a page number between 1 and $_pageCount.',
        isError: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ref.read(pdfEngineProvider).applyDigitalSignature(
        bytes,
        fileName: FileService.getFileName(_path ?? 'Document.pdf'),
        signerName: signer,
        reason: _reasonController.text.trim().isEmpty
            ? 'Digitally approved'
            : _reasonController.text.trim(),
        pageNumber: page,
        signaturePngBytes: _signaturePng,
      );
      if (!mounted) return;
      setState(() {
        _bytes = result;
      });
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: result,
        fileName:
            '${FileService.getFileName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_Signed.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Digital Signature',
        title: 'Signed by $signer',
        detail:
            'Page $page · ${_reasonController.text.trim().isEmpty ? 'Digitally approved' : _reasonController.text.trim()}',
      );
      await _verifyCurrentPdf(result);
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Signing failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ToolScaffold(
      title: 'Digital Signature',
      subtitle:
          'Draw your signature and stamp it with signer identity, reason and timestamp — works fully offline.',
      icon: Icons.draw_outlined,
      accent: const Color(0xFF2563EB),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF file to sign',
          buttonLabel: 'Select PDF',
          icon: Icons.draw_outlined,
          accent: const Color(0xFF2563EB),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Signer details',
            icon: Icons.badge_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('signature_signer'),
                  controller: _signerController,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Signer name',
                    hintText: 'e.g. Aarav Sharma',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonController,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    hintText: 'e.g. Approved for release',
                    prefixIcon: Icon(Icons.notes_rounded),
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
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Hand-drawn or uploaded signature',
            icon: Icons.gesture_rounded,
            trailing: Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : _uploadSignature,
                  icon: const Icon(Icons.upload_file_outlined, size: 17),
                  label: const Text('Upload Image'),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _drawSignature,
                  icon: const Icon(Icons.draw_outlined, size: 18),
                  label: Text(_signaturePng == null ? 'Draw' : 'Redraw'),
                ),
              ],
            ),
            child: _signaturePng == null
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.dividerColor.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.gesture_rounded,
                          size: 30,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'No signature drawn yet — tap Draw to sign with your finger or mouse. You can also sign with a stylised name stamp.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.62,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Image.memory(
                      _signaturePng!,
                      height: 96,
                      fit: BoxFit.contain,
                    ),
                  ),
          ),
          ToolPrimaryButton(
            icon: Icons.verified_outlined,
            color: const Color(0xFF2563EB),
            label: 'Sign PDF & Save As…',
            busy: _busy,
            onPressed: _sign,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _verifyCurrentPdf(),
            icon: const Icon(Icons.verified_user_outlined),
            label: const Text('Verify Signatures in Selected PDF'),
          ),
          if (_verifiedSignatures != null) ...[
            const SizedBox(height: 12),
            ToolSectionCard(
              title:
                  'Signature verification (${_verifiedSignatures!.length} found)',
              icon: Icons.fact_check_outlined,
              child: _verifiedSignatures!.isEmpty
                  ? const Text(
                      'No digital signature blocks or embedded certificates were detected.',
                      style: TextStyle(fontSize: 12.5),
                    )
                  : Column(
                      children: [
                        for (final sig in _verifiedSignatures!)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              sig['cryptographicallyValid'] == true
                                  ? Icons.verified_rounded
                                  : Icons.warning_amber_rounded,
                              color: sig['cryptographicallyValid'] == true
                                  ? const Color(0xFF10B981)
                                  : Colors.orange,
                            ),
                            title: Text(
                              'Signer: ${sig['signerName'] ?? 'Unknown'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              'Reason: ${sig['reason'] ?? ''}\n'
                              'Certificate: ${sig['signingCertificate'] ?? ''}\n'
                              'Status: ${sig['cryptographicallyValid'] == true ? 'Valid / Unaltered' : 'Tampered or unverified'}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ],
      ],
    );
  }
}
