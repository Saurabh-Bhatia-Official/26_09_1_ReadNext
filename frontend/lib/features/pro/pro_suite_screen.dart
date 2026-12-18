import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/local_storage/file_storage.dart';
import '../../core/services/pdf_engine_service.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';

enum ProModuleKind {
  editor(36, 'Advanced PDF Editor', Icons.edit_document),
  signature(37, 'Digital Signature', Icons.draw_outlined),
  ocr(38, 'Smart OCR (EN/HI/MR)', Icons.document_scanner_outlined),
  officeConvert(39, 'PDF to Word/Excel/PPT', Icons.transform_rounded),
  compare(40, 'Compare PDFs', Icons.compare_rounded),
  repair(41, 'Repair PDF', Icons.build_circle_outlined),
  batch(42, 'Batch Process', Icons.layers_rounded),
  forms(43, 'Form Fill & Create', Icons.dynamic_form_outlined),
  redact(44, 'Redact & Secure Pro', Icons.visibility_off_outlined),
  advConvert(45, 'Advanced Convert & Layout', Icons.tune_rounded),
  cloudWorkspace(46, 'Workspace & Cloud Backup', Icons.cloud_upload_outlined),
  collaboration(47, 'Collaboration & Sharing', Icons.group_add_outlined),
  analytics(48, 'Advanced Analytics', Icons.insights_rounded),
  customization(49, 'Advanced Customization', Icons.palette_outlined),
  enterprise(50, 'Enterprise Tools', Icons.admin_panel_settings_outlined);

  const ProModuleKind(this.moduleNumber, this.title, this.icon);
  final int moduleNumber;
  final String title;
  final IconData icon;
}

class ProSuiteScreen extends ConsumerStatefulWidget {
  const ProSuiteScreen({
    super.key,
    this.initialModule = ProModuleKind.editor,
    required this.onGoToSettings,
  });

  final ProModuleKind initialModule;
  final VoidCallback onGoToSettings;

  @override
  ConsumerState<ProSuiteScreen> createState() => _ProSuiteScreenState();
}

class _ProSuiteScreenState extends ConsumerState<ProSuiteScreen> {
  late ProModuleKind _selected;
  DocumentModel? _targetDoc;
  DocumentModel? _compareRightDoc;
  bool _busy = false;
  String? _status;

  // 36 Editor
  final _editTextCtrl = TextEditingController(text: 'Reviewed & Updated in ReadNext Pro');
  int _editPage = 1;
  double _editX = 0.12;
  double _editY = 0.16;

  // 37 Signature
  final _signerCtrl = TextEditingController(text: 'Authorized Signatory');
  final _reasonCtrl = TextEditingController(text: 'Document Approved');
  final List<Offset?> _sigStrokes = [];

  // 38 OCR
  String _ocrLang = 'eng';
  String _ocrOutput = '';

  // 39 Office Convert
  String _officeFormat = 'docx';

  // 40 Compare
  PdfCompareOutput? _compareResult;

  // 42 Batch
  final Set<String> _batchDocIds = {};
  String _batchOp = 'watermark';
  double _batchProgress = 0;
  final List<String> _batchReport = [];

  // 43 Forms
  final List<({String name, String label, bool requiredField, TextEditingController ctrl})> _formFields = [];
  final _newFieldNameCtrl = TextEditingController();
  bool _newFieldRequired = true;

  // 44 Redact
  int _redactPage = 1;
  double _redactX = 0.12;
  double _redactY = 0.22;
  final double _redactW = 0.45;
  final double _redactH = 0.08;
  final List<({int pageNumber, double x, double y, double w, double h})> _redactBoxes = [];

  // 45 Adv Convert
  String _advPageSize = 'a4';
  double _advMargin = 20;

  // 46 Cloud & Workspaces
  final _wsNameCtrl = TextEditingController();
  final _wsDescCtrl = TextEditingController();
  List<WorkspaceModel> _workspaces = const [];
  List<Map<String, dynamic>> _cloudBackups = const [];

  // 47 Collaboration
  final _shareUsernameCtrl = TextEditingController();
  String _sharePermission = 'VIEW';
  List<CollaborationModel> _collaborations = const [];

  // 50 Enterprise
  List<Map<String, dynamic>> _auditLogs = const [];
  List<Map<String, dynamic>> _enterpriseUsers = const [];

  @override
  void initState() {
    super.initState();
    _selected = widget.initialModule;
    _formFields.add((
      name: 'full_name',
      label: 'Full Name',
      requiredField: true,
      ctrl: TextEditingController(),
    ));
    _formFields.add((
      name: 'department',
      label: 'Department',
      requiredField: false,
      ctrl: TextEditingController(),
    ));
    Future.microtask(_loadProData);
  }

  @override
  void didUpdateWidget(covariant ProSuiteScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialModule != widget.initialModule) {
      _selected = widget.initialModule;
    }
  }

  @override
  void dispose() {
    _editTextCtrl.dispose();
    _signerCtrl.dispose();
    _reasonCtrl.dispose();
    _newFieldNameCtrl.dispose();
    _wsNameCtrl.dispose();
    _wsDescCtrl.dispose();
    _shareUsernameCtrl.dispose();
    for (final f in _formFields) {
      f.ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _loadProData() async {
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (user == null || !auth.isPro) return;
    final repo = ref.read(libraryRepoProvider);
    final ws = await repo.listWorkspaces(user.id);
    final collabs = await repo.listCollaborations(user.id);
    final audits = await repo.listAuditLogs(user.id);
    List<Map<String, dynamic>> backups = const [];
    List<Map<String, dynamic>> entUsers = const [];

    final api = ref.read(apiClientProvider);
    if (api.hasToken) {
      try {
        final bRes = await api.getJson('/v1/pro/cloud-backups');
        backups = ((bRes['data'] as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>();
      } catch (_) {}
      try {
        final uRes = await api.getJson('/v1/pro/enterprise/users');
        entUsers = ((uRes['data'] as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>();
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _workspaces = ws;
        _collaborations = collabs;
        _auditLogs = audits;
        _cloudBackups = backups;
        _enterpriseUsers = entUsers;
      });
    }
  }

  Future<void> _runTask(Future<void> Function(Stopwatch sw) body) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    final sw = Stopwatch()..start();
    try {
      await body(sw);
    } catch (e) {
      if (mounted) setState(() => _status = 'Error: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      sw.stop();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<DocumentModel> _savePdf(String fileName, Uint8List bytes, String opType, String summary, int ms) async {
    final user = ref.read(authProvider).user!;
    final inspected = await ref.read(pdfEngineProvider).inspectPdf(bytes);
    final doc = await ref.read(libraryRepoProvider).importPdfBytes(
          userId: user.id,
          fileName: fileName,
          bytes: bytes,
          pageCount: inspected.pageCount,
          extractedText: inspected.extractedText,
        );
    await ref.read(libraryRepoProvider).recordOperation(
          userId: user.id,
          documentId: doc.id,
          operationType: opType,
          inputSummary: summary,
          outputPath: doc.localPath,
          outputSize: bytes.length,
          durationMs: ms,
        );
    await ref.read(libraryRepoProvider).recordAudit(user.id, user.username, opType, 'DOCUMENT', doc.id, summary);
    await ref.read(libraryProvider.notifier).reload();
    await _loadProData();
    return doc;
  }

  Future<Uint8List?> _renderSignaturePng() async {
    if (_sigStrokes.whereType<Offset>().length < 2) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < _sigStrokes.length - 1; i++) {
      final a = _sigStrokes[i];
      final b = _sigStrokes[i + 1];
      if (a != null && b != null) {
        canvas.drawLine(a, b, paint);
      }
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(320, 110);
    final bd = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bd?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final lib = ref.watch(libraryProvider);
    final docs = lib.documents;
    if (docs.isEmpty) {
      _targetDoc = null;
      _compareRightDoc = null;
    } else {
      if (_targetDoc == null || !docs.any((d) => d.id == _targetDoc!.id)) {
        _targetDoc = docs.first;
      } else {
        _targetDoc = docs.firstWhere((d) => d.id == _targetDoc!.id);
      }
      if (_compareRightDoc == null || !docs.any((d) => d.id == _compareRightDoc!.id)) {
        _compareRightDoc = docs.length > 1 ? docs[1] : docs.first;
      }
    }

    if (!auth.isPro) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ProUpgradePrompt(
          moduleTitle: 'Module ${_selected.moduleNumber}: ${_selected.title}',
          description: 'Modules 36–50 are part of ReadNext Pro. Use the test payment flow in Settings to unlock all Pro features instantly without deleting any Free data.',
          onUpgradePressed: widget.onGoToSettings,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final wide = w >= 880;
        final selector = _buildSelector(context, wide);
        final body = _buildWorkspace(context, docs, lib);

        return Padding(
          padding: EdgeInsets.all(w < 600 ? 12 : 20),
          child: MaxWidthContainer(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 270, child: selector),
                      const SizedBox(width: 16),
                      Expanded(child: body),
                    ],
                  )
                : Column(
                    children: [
                      selector,
                      const SizedBox(height: 12),
                      Expanded(child: body),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildSelector(BuildContext context, bool wide) {
    if (!wide) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: ProModuleKind.values
              .map((m) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(m.icon, size: 16),
                      label: Text('${m.moduleNumber}. ${m.title}'),
                      selected: _selected == m,
                      onSelected: (_) => setState(() {
                        _selected = m;
                        _status = null;
                      }),
                    ),
                  ))
              .toList(),
        ),
      );
    }

    return Card(
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: ProModuleKind.values.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final m = ProModuleKind.values[i];
          return ListTile(
            selected: _selected == m,
            leading: Icon(m.icon, size: 20),
            title: Text('${m.moduleNumber}. ${m.title}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            trailing: const ProBadge(compact: true),
            onTap: () => setState(() {
              _selected = m;
              _status = null;
            }),
          );
        },
      ),
    );
  }

  Widget _buildWorkspace(BuildContext context, List<DocumentModel> docs, LibraryState lib) {
    final cs = Theme.of(context).colorScheme;
    final needsDocPicker = {
      ProModuleKind.editor,
      ProModuleKind.signature,
      ProModuleKind.officeConvert,
      ProModuleKind.compare,
      ProModuleKind.forms,
      ProModuleKind.redact,
      ProModuleKind.advConvert,
    }.contains(_selected);

    return Card(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_selected.icon, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Module ${_selected.moduleNumber} — ${_selected.title}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                const ProBadge(),
              ],
            ),
            const Divider(height: 24),
            if (needsDocPicker && docs.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: docs.any((d) => d.id == _targetDoc?.id) ? _targetDoc?.id : null,
                decoration: InputDecoration(labelText: _selected == ProModuleKind.compare ? 'Left / Base PDF' : 'Target PDF'),
                items: docs.map((d) => DropdownMenuItem(value: d.id, child: Text('${d.title} (${d.pageCount}p)'))).toList(),
                onChanged: (id) => setState(() => _targetDoc = docs.where((d) => d.id == id).firstOrNull),
              ),
              const SizedBox(height: 14),
            ],
            _buildModuleContent(context, docs, lib),
            if (_busy) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (_status != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _status!.startsWith('Error') ? cs.errorContainer : cs.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(_status!),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildModuleContent(BuildContext context, List<DocumentModel> docs, LibraryState lib) {
    final engine = ref.read(pdfEngineProvider);
    final user = ref.read(authProvider).user!;
    final appearance = ref.watch(appearanceProvider);
    final df = DateFormat('MMM d, HH:mm');

    switch (_selected) {
      case ProModuleKind.editor:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(controller: _editTextCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Text Overlay Content')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    min: 1,
                    max: (_targetDoc?.pageCount ?? 1).toDouble().clamp(1, 200),
                    divisions: (_targetDoc?.pageCount ?? 1) > 1 ? (_targetDoc!.pageCount - 1) : null,
                    label: 'Page $_editPage',
                    value: _editPage.toDouble().clamp(1, (_targetDoc?.pageCount ?? 1).toDouble()),
                    onChanged: (v) => setState(() => _editPage = v.round()),
                  ),
                ),
                Text('Page $_editPage'),
              ],
            ),
            Text('Position X: ${(_editX * 100).round()}% • Y: ${(_editY * 100).round()}%'),
            Slider(min: 0.05, max: 0.75, value: _editX, onChanged: (v) => setState(() => _editX = v)),
            Slider(min: 0.05, max: 0.85, value: _editY, onChanged: (v) => setState(() => _editY = v)),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                        final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                        if (bytes == null) throw Exception('PDF missing');
                        final out = await engine.applyAdvancedTextEdit(
                          bytes,
                          pageNumber: _editPage,
                          text: _editTextCtrl.text.trim(),
                          xRatio: _editX,
                          yRatio: _editY,
                        );
                        await _savePdf('${_targetDoc!.title}_edited.pdf', out, 'PRO_EDIT', 'Added text block on page $_editPage', sw.elapsedMilliseconds);
                        setState(() => _status = 'Edited PDF saved to library.');
                      }),
              icon: const Icon(Icons.save_rounded),
              label: const Text('Apply Page Edit & Save'),
            ),
          ],
        );

      case ProModuleKind.signature:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(controller: _signerCtrl, decoration: const InputDecoration(labelText: 'Signer Name')),
            const SizedBox(height: 10),
            TextField(controller: _reasonCtrl, decoration: const InputDecoration(labelText: 'Signing Reason')),
            const SizedBox(height: 12),
            const Text('Draw your signature below:'),
            const SizedBox(height: 6),
            Container(
              height: 115,
              width: 320,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(10),
              ),
              child: GestureDetector(
                onPanUpdate: (d) {
                  if (d.localPosition.dx >= 0 && d.localPosition.dx <= 320 && d.localPosition.dy >= 0 && d.localPosition.dy <= 115) {
                    setState(() => _sigStrokes.add(d.localPosition));
                  }
                },
                onPanEnd: (_) => setState(() => _sigStrokes.add(null)),
                child: CustomPaint(painter: _SigPadPainter(_sigStrokes)),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                TextButton(onPressed: () => setState(() => _sigStrokes.clear()), child: const Text('Clear Signature')),
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask((sw) async {
                            final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                            if (bytes == null) throw Exception('PDF missing');
                            final sigPng = await _renderSignaturePng();
                            final signed = await engine.applyDigitalSignature(
                              bytes,
                              signerName: _signerCtrl.text.trim(),
                              reason: _reasonCtrl.text.trim(),
                              pageNumber: _targetDoc!.pageCount,
                              signaturePngBytes: sigPng,
                            );
                            await _savePdf('${_targetDoc!.title}_signed.pdf', signed, 'DIGITAL_SIGN',
                                'Digitally signed by ${_signerCtrl.text.trim()}', sw.elapsedMilliseconds);
                            setState(() => _status = 'Signed PDF saved & signature metadata recorded.');
                          }),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Sign Last Page & Save'),
                ),
              ],
            ),
          ],
        );

      case ProModuleKind.ocr:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _ocrLang,
              decoration: const InputDecoration(labelText: 'OCR Language'),
              items: const [
                DropdownMenuItem(value: 'eng', child: Text('English (eng)')),
                DropdownMenuItem(value: 'hin', child: Text('Hindi / हिन्दी (hin)')),
                DropdownMenuItem(value: 'mar', child: Text('Marathi / मराठी (mar)')),
                DropdownMenuItem(value: 'eng+hin+mar', child: Text('Multi-Language (English + Hindi + Marathi)')),
              ],
              onChanged: (v) => setState(() => _ocrLang = v ?? 'eng'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask((sw) async {
                            final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                            if (bytes == null) throw Exception('PDF missing');
                            final res = await engine.runSmartOcr(bytes, fileName: _targetDoc!.fileName, language: _ocrLang);
                            if (res.text.isNotEmpty) {
                              await ref.read(libraryRepoProvider).updateDocumentTextIndex(_targetDoc!.id, res.text, ocrLanguage: _ocrLang);
                            }
                            setState(() {
                              _ocrOutput = res.text;
                              _status = '${res.engineName}: ${res.note}';
                            });
                          }),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Run OCR on Selected PDF'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _runTask((sw) async {
                            final files = await FilePicker.pickFiles(type: FileType.image);
                            if (files.isEmpty) return;
                            final f = files.first;
                            final bytes = await f.readAsBytes();
                            final res = await engine.runSmartOcr(bytes, fileName: f.name, language: _ocrLang);
                            setState(() {
                              _ocrOutput = res.text;
                              _status = '${res.engineName}: ${res.note}';
                            });
                          }),
                  icon: const Icon(Icons.image_search_rounded),
                  label: const Text('OCR Scanned Image'),
                ),
                if (_ocrOutput.isNotEmpty)
                  TextButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(ClipboardData(text: _ocrOutput));
                      if (mounted) messenger.showSnackBar(const SnackBar(content: Text('OCR text copied')));
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copy Text'),
                  ),
              ],
            ),
            if (_ocrOutput.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 260),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).dividerColor),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(child: SelectableText(_ocrOutput)),
              ),
            ],
          ],
        );

      case ProModuleKind.officeConvert:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'docx', label: Text('Word (.docx)')),
                ButtonSegment(value: 'xlsx', label: Text('Excel (.xlsx)')),
                ButtonSegment(value: 'pptx', label: Text('PowerPoint (.pptx)')),
              ],
              selected: {_officeFormat},
              onSelectionChanged: (s) => setState(() => _officeFormat = s.first),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                        final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                        if (bytes == null) throw Exception('PDF missing');
                        final out = await engine.convertPdfToOffice(bytes, format: _officeFormat);
                        final fileName = '${_targetDoc!.title}.$_officeFormat';
                        final outPath = await LocalFileStorage.resolveExportPath(fileName);
                        if (!kIsWeb) await File(outPath).writeAsBytes(out);
                        await ref.read(libraryRepoProvider).recordOperation(
                              userId: user.id,
                              documentId: _targetDoc!.id,
                              operationType: 'PDF_TO_${_officeFormat.toUpperCase()}',
                              inputSummary: 'Converted ${_targetDoc!.title} to .$_officeFormat',
                              outputPath: outPath,
                              outputSize: out.length,
                              durationMs: sw.elapsedMilliseconds,
                            );
                        await ref.read(libraryProvider.notifier).reload();
                        try {
                          await SharePlus.instance.share(
                            ShareParams(files: [kIsWeb ? XFile.fromData(out, name: fileName) : XFile(outPath)]),
                          );
                        } catch (_) {}
                        setState(() => _status = 'Converted to $fileName (${(out.length / 1024).toStringAsFixed(1)} KB).');
                      }),
              icon: const Icon(Icons.transform_rounded),
              label: const Text('Convert & Export Office File'),
            ),
          ],
        );

      case ProModuleKind.compare:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (docs.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: docs.any((d) => d.id == _compareRightDoc?.id) ? _compareRightDoc?.id : null,
                decoration: const InputDecoration(labelText: 'Right / Comparison PDF'),
                items: docs.map((d) => DropdownMenuItem(value: d.id, child: Text('${d.title} (${d.pageCount}p)'))).toList(),
                onChanged: (id) => setState(() => _compareRightDoc = docs.where((d) => d.id == id).firstOrNull),
              ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null || _compareRightDoc == null
                  ? null
                  : () => _runTask((sw) async {
                        final left = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                        final right = await LocalFileStorage.readBytes(_compareRightDoc!.storageKey, localPath: _compareRightDoc!.localPath);
                        if (left == null || right == null) throw Exception('Both PDFs must be available locally.');
                        final res = await engine.comparePdfs(left, right);
                        setState(() {
                          _compareResult = res;
                          _status = 'Compared ${res.leftPages} vs ${res.rightPages} pages — ${res.changedPages} page(s) differ.';
                        });
                      }),
              icon: const Icon(Icons.compare_rounded),
              label: const Text('Compare Two PDFs'),
            ),
            if (_compareResult != null) ...[
              const SizedBox(height: 14),
              ..._compareResult!.diffs.map((d) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(d.identical ? Icons.check_circle_outline : Icons.difference_outlined,
                          color: d.identical ? Colors.green : Colors.orange),
                      title: Text('Page ${d.pageNumber}: ${d.identical ? 'Identical' : '+${d.addedLines} / -${d.removedLines} lines'}'),
                      subtitle: Text('Left: ${d.leftPreview}\nRight: ${d.rightPreview}', maxLines: 4, overflow: TextOverflow.ellipsis),
                    ),
                  )),
            ],
          ],
        );

      case ProModuleKind.repair:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pick any PDF from disk or library to diagnose and rebuild its cross-reference structure:'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask((sw) async {
                            final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                            if (bytes == null) throw Exception('PDF missing');
                            final res = await engine.repairPdf(bytes);
                            if (res.repaired && res.bytes != null) {
                              await _savePdf('${_targetDoc!.title}_repaired.pdf', res.bytes!, 'REPAIR_PDF', res.message, sw.elapsedMilliseconds);
                            }
                            setState(() => _status = res.message);
                          }),
                  icon: const Icon(Icons.build_circle_outlined),
                  label: const Text('Repair Selected Library PDF'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _runTask((sw) async {
                            final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
                            if (files.isEmpty) return;
                            final f = files.first;
                            final bytes = await f.readAsBytes();
                            final res = await engine.repairPdf(bytes);
                            if (res.repaired && res.bytes != null) {
                              await _savePdf('repaired_${f.name}', res.bytes!, 'REPAIR_PDF', res.message, sw.elapsedMilliseconds);
                            }
                            setState(() => _status = res.message);
                          }),
                  icon: const Icon(Icons.file_open_outlined),
                  label: const Text('Pick External PDF to Repair'),
                ),
              ],
            ),
          ],
        );

      case ProModuleKind.batch:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select multiple PDFs and run an operation in batch:'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: docs
                  .map((d) => FilterChip(
                        label: Text(d.title),
                        selected: _batchDocIds.contains(d.id),
                        onSelected: (v) => setState(() => v ? _batchDocIds.add(d.id) : _batchDocIds.remove(d.id)),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _batchOp,
              decoration: const InputDecoration(labelText: 'Batch Operation'),
              items: const [
                DropdownMenuItem(value: 'watermark', child: Text('Apply "CONFIDENTIAL" Watermark')),
                DropdownMenuItem(value: 'compress', child: Text('Compress PDFs (Balanced)')),
                DropdownMenuItem(value: 'numbers', child: Text('Add Page Numbers')),
                DropdownMenuItem(value: 'docx', child: Text('Convert to Word (.docx)')),
              ],
              onChanged: (v) => setState(() => _batchOp = v ?? 'watermark'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _busy || _batchDocIds.isEmpty
                  ? null
                  : () => _runTask((sw) async {
                        _batchReport.clear();
                        final selectedDocs = docs.where((d) => _batchDocIds.contains(d.id)).toList();
                        for (int i = 0; i < selectedDocs.length; i++) {
                          final d = selectedDocs[i];
                          try {
                            final b = await LocalFileStorage.readBytes(d.storageKey, localPath: d.localPath);
                            if (b == null) throw Exception('File bytes missing');
                            if (_batchOp == 'watermark') {
                              final out = await engine.addWatermark(b, text: 'CONFIDENTIAL');
                              await _savePdf('${d.title}_wm.pdf', out, 'BATCH_WATERMARK', 'Batch watermarked ${d.title}', 0);
                            } else if (_batchOp == 'compress') {
                              final out = await engine.compressPdf(b);
                              await _savePdf('${d.title}_comp.pdf', out, 'BATCH_COMPRESS', 'Batch compressed ${d.title}', 0);
                            } else if (_batchOp == 'numbers') {
                              final out = await engine.addPageNumbersAndHeaderFooter(b);
                              await _savePdf('${d.title}_num.pdf', out, 'BATCH_NUMBERS', 'Batch numbered ${d.title}', 0);
                            } else {
                              final out = await engine.convertPdfToOffice(b, format: 'docx');
                              final p = await LocalFileStorage.resolveExportPath('${d.title}.docx');
                              if (!kIsWeb) await File(p).writeAsBytes(out);
                            }
                            _batchReport.add('SUCCESS: ${d.title}');
                          } catch (e) {
                            _batchReport.add('FAILED: ${d.title} ($e)');
                          }
                          setState(() => _batchProgress = (i + 1) / selectedDocs.length);
                        }
                        setState(() => _status = 'Batch complete: ${selectedDocs.length} file(s) processed.');
                      }),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('Run Batch (${_batchDocIds.length} files)'),
            ),
            if (_batchProgress > 0) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _batchProgress),
            ],
            ..._batchReport.map((r) => Padding(padding: const EdgeInsets.only(top: 4), child: Text(r, style: const TextStyle(fontSize: 12.5)))),
          ],
        );

      case ProModuleKind.forms:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: TextField(controller: _newFieldNameCtrl, decoration: const InputDecoration(labelText: 'New Form Field Label'))),
                const SizedBox(width: 8),
                FilterChip(label: const Text('Required'), selected: _newFieldRequired, onSelected: (v) => setState(() => _newFieldRequired = v)),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    final lbl = _newFieldNameCtrl.text.trim();
                    if (lbl.isEmpty) return;
                    setState(() {
                      _formFields.add((
                        name: lbl.toLowerCase().replaceAll(RegExp(r'\W+'), '_'),
                        label: lbl,
                        requiredField: _newFieldRequired,
                        ctrl: TextEditingController(),
                      ));
                      _newFieldNameCtrl.clear();
                    });
                  },
                  child: const Text('Add Field'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._formFields.map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: f.ctrl,
                    decoration: InputDecoration(labelText: '${f.label}${f.requiredField ? ' *' : ''}'),
                  ),
                )),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                        for (final f in _formFields) {
                          if (f.requiredField && f.ctrl.text.trim().isEmpty) {
                            throw Exception('Required form field "${f.label}" cannot be empty.');
                          }
                        }
                        final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                        if (bytes == null) throw Exception('PDF missing');
                        final map = {for (final f in _formFields) f.label: f.ctrl.text.trim()};
                        final out = await engine.exportWithLayoutAndFormValues(bytes, formValues: map);
                        await _savePdf('${_targetDoc!.title}_filled.pdf', out, 'FORM_FILL', 'Saved filled form values', sw.elapsedMilliseconds);
                        setState(() => _status = 'Validated & saved filled PDF form.');
                      }),
              icon: const Icon(Icons.check_box_outlined),
              label: const Text('Validate & Save Filled Form PDF'),
            ),
          ],
        );

      case ProModuleKind.redact:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add permanent opaque redaction regions (flattens page raster so original text cannot be recovered):'),
            const SizedBox(height: 10),
            Text('Page $_redactPage • X=${(_redactX * 100).round()}% Y=${(_redactY * 100).round()}% W=${(_redactW * 100).round()}% H=${(_redactH * 100).round()}%'),
            Slider(min: 1, max: (_targetDoc?.pageCount ?? 1).toDouble().clamp(1, 200), value: _redactPage.toDouble().clamp(1, (_targetDoc?.pageCount ?? 1).toDouble()), onChanged: (v) => setState(() => _redactPage = v.round())),
            Slider(min: 0.0, max: 0.85, value: _redactX, onChanged: (v) => setState(() => _redactX = v)),
            Slider(min: 0.0, max: 0.85, value: _redactY, onChanged: (v) => setState(() => _redactY = v)),
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(() => _redactBoxes.add((pageNumber: _redactPage, x: _redactX, y: _redactY, w: _redactW, h: _redactH))),
                  icon: const Icon(Icons.add_box_outlined),
                  label: Text('Add Redaction Box (${_redactBoxes.length})'),
                ),
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null || _redactBoxes.isEmpty
                      ? null
                      : () => _runTask((sw) async {
                            final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                            if (bytes == null) throw Exception('PDF missing');
                            final out = await engine.applyPermanentRedactions(bytes, _redactBoxes);
                            await _savePdf('${_targetDoc!.title}_redacted.pdf', out, 'REDACT_PRO', 'Permanently redacted ${_redactBoxes.length} region(s)', sw.elapsedMilliseconds);
                            _redactBoxes.clear();
                            setState(() => _status = 'Redacted PDF saved. Redacted text streams permanently scrubbed.');
                          }),
                  icon: const Icon(Icons.security_rounded),
                  label: const Text('Apply Permanent Redaction'),
                ),
              ],
            ),
          ],
        );

      case ProModuleKind.advConvert:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _advPageSize,
              decoration: const InputDecoration(labelText: 'Output Page Size'),
              items: const [
                DropdownMenuItem(value: 'a4', child: Text('A4 Standard')),
                DropdownMenuItem(value: 'letter', child: Text('US Letter')),
                DropdownMenuItem(value: 'legal', child: Text('US Legal')),
              ],
              onChanged: (v) => setState(() => _advPageSize = v ?? 'a4'),
            ),
            const SizedBox(height: 10),
            Text('Page Margin: ${_advMargin.round()} pt'),
            Slider(min: 0, max: 54, value: _advMargin, onChanged: (v) => setState(() => _advMargin = v)),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                        final bytes = await LocalFileStorage.readBytes(_targetDoc!.storageKey, localPath: _targetDoc!.localPath);
                        if (bytes == null) throw Exception('PDF missing');
                        final out = await engine.exportWithLayoutAndFormValues(bytes, pageSize: _advPageSize, margin: _advMargin);
                        await _savePdf('${_targetDoc!.title}_$_advPageSize.pdf', out, 'ADV_CONVERT', 'Re-formatted to $_advPageSize (margin=${_advMargin.round()})', sw.elapsedMilliseconds);
                        setState(() => _status = 'Converted PDF with custom $_advPageSize layout.');
                      }),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Apply Layout & Save'),
            ),
          ],
        );

      case ProModuleKind.cloudWorkspace:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Workspaces (${_workspaces.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: TextField(controller: _wsNameCtrl, decoration: const InputDecoration(labelText: 'Workspace Name'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _wsDescCtrl, decoration: const InputDecoration(labelText: 'Description'))),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    if (_wsNameCtrl.text.trim().isEmpty) return;
                    await ref.read(libraryRepoProvider).createWorkspace(user.id, _wsNameCtrl.text, _wsDescCtrl.text);
                    _wsNameCtrl.clear();
                    _wsDescCtrl.clear();
                    await _loadProData();
                  },
                  child: const Text('Create'),
                ),
              ],
            ),
            ..._workspaces.map((w) => ListTile(
                  leading: const Icon(Icons.workspaces_outlined),
                  title: Text(w.name),
                  subtitle: Text('${w.description ?? ''} • Quota: ${w.storageLimitMb} MB'),
                )),
            const Divider(height: 24),
            Text('Explicit Cloud Backup (User-Controlled — never silent)', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (docs.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: docs
                    .map((d) => ActionChip(
                          avatar: const Icon(Icons.cloud_upload_outlined, size: 17),
                          label: Text('Backup "${d.title}"'),
                          onPressed: () => _runTask((sw) async {
                            final api = ref.read(apiClientProvider);
                            if (!api.hasToken) throw Exception('Sign in with online Spring Boot backend to upload cloud backup.');
                            final bytes = await LocalFileStorage.readBytes(d.storageKey, localPath: d.localPath);
                            if (bytes == null) throw Exception('Local PDF missing');
                            await api.postMultipartJson(
                              '/v1/pro/cloud-backups/${d.id}',
                              files: [(field: 'file', fileName: d.fileName, bytes: bytes)],
                              fields: {if (d.checksum != null) 'checksum': d.checksum!},
                            );
                            await ref.read(libraryRepoProvider).updateDocument(d.copyWith(cloudBackedUp: true));
                            await _loadProData();
                            setState(() => _status = 'Explicit cloud backup uploaded for "${d.title}".');
                          }),
                        ))
                    .toList(),
              ),
            ..._cloudBackups.map((b) => ListTile(
                  leading: const Icon(Icons.cloud_done_rounded),
                  title: Text(b['fileName']?.toString() ?? 'Backup'),
                  subtitle: Text('${((b['fileSize'] as num? ?? 0) / 1024).toStringAsFixed(1)} KB'),
                )),
          ],
        );

      case ProModuleKind.collaboration:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 220,
                  child: TextField(controller: _shareUsernameCtrl, decoration: const InputDecoration(labelText: 'Collaborator Username')),
                ),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String>(
                    initialValue: _sharePermission,
                    decoration: const InputDecoration(labelText: 'Permission'),
                    items: const [
                      DropdownMenuItem(value: 'VIEW', child: Text('View Only')),
                      DropdownMenuItem(value: 'COMMENT', child: Text('Comment')),
                      DropdownMenuItem(value: 'EDIT', child: Text('Edit')),
                      DropdownMenuItem(value: 'ADMIN', child: Text('Admin')),
                    ],
                    onChanged: (v) => setState(() => _sharePermission = v ?? 'VIEW'),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (_shareUsernameCtrl.text.trim().isEmpty) return;
                    await ref.read(libraryRepoProvider).addCollaboration(
                          user.id,
                          documentId: _targetDoc?.id,
                          username: _shareUsernameCtrl.text.trim(),
                          permission: _sharePermission,
                        );
                    _shareUsernameCtrl.clear();
                    await _loadProData();
                  },
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Grant Access'),
                ),
              ],
            ),
            const Divider(height: 22),
            if (_collaborations.isEmpty)
              const Text('No active collaborations.')
            else
              ..._collaborations.map((c) => ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: Text('@${c.sharedWithUsername} • ${c.permission}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () async {
                        await ref.read(libraryRepoProvider).revokeCollaboration(c.id);
                        await _loadProData();
                      },
                    ),
                  )),
          ],
        );

      case ProModuleKind.analytics:
        final counts = <String, int>{};
        for (final op in lib.operations) {
          counts[op.operationType] = (counts[op.operationType] ?? 0) + 1;
        }
        final keys = counts.keys.toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                Chip(label: Text('Total PDFs: ${docs.length}')),
                Chip(label: Text('Total Pages: ${docs.fold<int>(0, (a, d) => a + d.pageCount)}')),
                Chip(label: Text('Favorites: ${docs.where((d) => d.isFavorite).length}')),
                Chip(label: Text('Operations: ${lib.operations.length}')),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 220,
              child: keys.isEmpty
                  ? const Center(child: Text('Perform PDF operations to visualize analytics.'))
                  : BarChart(
                      BarChartData(
                        barGroups: List.generate(
                          keys.length,
                          (i) => BarChartGroupData(
                            x: i,
                            barRods: [BarChartRodData(toY: counts[keys[i]]!.toDouble(), width: 18, borderRadius: BorderRadius.circular(4))],
                          ),
                        ),
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= keys.length) return const SizedBox.shrink();
                                final lbl = keys[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(lbl.length > 7 ? lbl.substring(0, 7) : lbl, style: const TextStyle(fontSize: 10)),
                                );
                              },
                            ),
                          ),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                      ),
                    ),
            ),
          ],
        );

      case ProModuleKind.customization:
        const accents = [Color(0xFF1D4ED8), Color(0xFF7C3AED), Color(0xFF059669), Color(0xFFDC2626), Color(0xFFD97706), Color(0xFF0F766E)];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Custom Accent Palette', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              children: accents
                  .map((c) => InkWell(
                        onTap: () => ref.read(appearanceProvider.notifier).setCustomAccent(c),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: c,
                          child: appearance.customSeedColor == c ? const Icon(Icons.check, color: Colors.white) : null,
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 16),
            Text('Typography Scale: ${appearance.fontScale.toStringAsFixed(2)}x'),
            Slider(
              min: 0.85,
              max: 1.20,
              value: appearance.fontScale,
              onChanged: (v) => ref.read(appearanceProvider.notifier).setFontScale(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Compact Dashboard Layout'),
              value: appearance.compactDashboard,
              onChanged: (v) => ref.read(appearanceProvider.notifier).setCompactDashboard(v),
            ),
          ],
        );

      case ProModuleKind.enterprise:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('RBAC & Enterprise Directory (${_enterpriseUsers.isEmpty ? 'Local Mode' : '${_enterpriseUsers.length} users'})',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (_enterpriseUsers.isEmpty)
              Text('Active User: @${user.username} • Role: ${user.role} • Plan: ${user.plan} (Connect backend to administer multi-user roles.)')
            else
              ..._enterpriseUsers.map((u) => ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text('${u['displayName']} (@${u['username']})'),
                    subtitle: Text('Role: ${u['role']} • Plan: ${u['plan']}'),
                  )),
            const Divider(height: 22),
            Text('Audit Trail (${_auditLogs.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (_auditLogs.isEmpty)
              const Text('No audit events recorded yet.')
            else
              ..._auditLogs.take(20).map((a) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.verified_user_outlined, size: 18),
                    title: Text('${a['action']} • ${a['details'] ?? ''}'),
                    subtitle: Text('By ${a['actor_username']} • ${df.format(DateTime.fromMillisecondsSinceEpoch(a['created_at'] as int))}'),
                  )),
          ],
        );
    }
  }
}

class _SigPadPainter extends CustomPainter {
  _SigPadPainter(this.points);
  final List<Offset?> points;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      if (a != null && b != null) canvas.drawLine(a, b, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SigPadPainter oldDelegate) => true;
}
