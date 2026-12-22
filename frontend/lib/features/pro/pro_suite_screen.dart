import 'dart:async';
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
  final _editTextCtrl = TextEditingController(
    text: 'Reviewed & Updated in ReadNext Pro',
  );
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
  final List<
    ({
      String name,
      String label,
      bool requiredField,
      TextEditingController ctrl,
    })
  >
  _formFields = [];
  final _newFieldNameCtrl = TextEditingController();
  bool _newFieldRequired = true;

  // 44 Redact
  int _redactPage = 1;
  double _redactX = 0.12;
  double _redactY = 0.22;
  final double _redactW = 0.45;
  final double _redactH = 0.08;
  final List<({int pageNumber, double x, double y, double w, double h})>
  _redactBoxes = [];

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
      if (_selected == ProModuleKind.collaboration &&
          !ref.read(authProvider).isPro) {
        unawaited(_loadProData());
      }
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

  void _selectModule(ProModuleKind module) {
    setState(() {
      _selected = module;
      _status = null;
    });
    if (module == ProModuleKind.collaboration &&
        !ref.read(authProvider).isPro) {
      unawaited(_loadProData());
    }
  }

  Future<void> _loadProData() async {
    if (!mounted) return;
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (user == null) return;
    final repo = ref.read(libraryRepoProvider);
    final api = ref.read(apiClientProvider);
    if (!auth.isPro) {
      if (_selected != ProModuleKind.collaboration) return;
      if (!api.hasToken) {
        setState(() {
          _collaborations = const [];
          _status = 'Sign in to the ReadNext backend to view shared PDFs.';
        });
        return;
      }
      try {
        final response = await api.getJson('/v1/pro/collaborations');
        final collaborations =
            ((response['data'] as List<dynamic>?) ?? const [])
                .map(
                  (item) =>
                      _collaborationFromJson(item as Map<String, dynamic>),
                )
                .toList();
        if (mounted) setState(() => _collaborations = collaborations);
      } catch (error) {
        if (mounted) {
          setState(() => _status = 'Unable to load shared PDFs: $error');
        }
      }
      return;
    }

    var ws = await repo.listWorkspaces(user.id);
    var collabs = await repo.listCollaborations(user.id);
    var audits = await repo.listAuditLogs(user.id);
    List<Map<String, dynamic>> backups = const [];
    List<Map<String, dynamic>> entUsers = const [];
    String? loadError;
    if (api.hasToken) {
      try {
        final workspaces = await api.getJson('/v1/pro/workspaces');
        ws = ((workspaces['data'] as List<dynamic>?) ?? const [])
            .map((item) => _workspaceFromJson(item as Map<String, dynamic>))
            .toList();
        final collaborations = await api.getJson('/v1/pro/collaborations');
        collabs = ((collaborations['data'] as List<dynamic>?) ?? const [])
            .map((item) => _collaborationFromJson(item as Map<String, dynamic>))
            .toList();
        final bRes = await api.getJson('/v1/pro/cloud-backups');
        backups = ((bRes['data'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>();
        if (user.isAdmin) {
          final uRes = await api.getJson('/v1/pro/enterprise/users');
          entUsers = ((uRes['data'] as List<dynamic>?) ?? const [])
              .cast<Map<String, dynamic>>();
          final auditRes = await api.getJson(
            '/v1/pro/enterprise/audit-logs?page=0&size=100',
          );
          final auditData = auditRes['data'] as Map<String, dynamic>;
          audits = ((auditData['items'] as List<dynamic>?) ?? const [])
              .map((item) => _auditLogFromJson(item as Map<String, dynamic>))
              .toList();
        } else {
          audits = const [];
        }
      } catch (error) {
        loadError = 'Unable to load online Pro data: $error';
      }
    }

    if (mounted) {
      setState(() {
        _workspaces = ws;
        _collaborations = collabs;
        _auditLogs = audits;
        _cloudBackups = backups;
        _enterpriseUsers = entUsers;
        if (loadError != null) _status = 'Error: $loadError';
      });
    }
  }

  WorkspaceModel _workspaceFromJson(Map<String, dynamic> json) =>
      WorkspaceModel(
        id: json['id'] as String,
        ownerId: json['ownerId'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        storageLimitMb: (json['storageLimitMb'] as num?)?.toInt() ?? 10240,
        storageUsedBytes: (json['storageUsedBytes'] as num?)?.toInt() ?? 0,
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );

  CollaborationModel _collaborationFromJson(Map<String, dynamic> json) =>
      CollaborationModel(
        id: json['id'] as String,
        workspaceId: json['workspaceId'] as String?,
        documentId: json['documentId'] as String?,
        ownerId: json['ownerId'] as String,
        sharedWithUsername: json['sharedWithUsername'] as String,
        permission: json['permission'] as String,
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> _auditLogFromJson(Map<String, dynamic> json) => {
    'action': json['action'],
    'details': json['details'],
    'actor_username': json['actorUsername'],
    'created_at': (json['createdAt'] as num?)?.toInt() ?? 0,
  };

  Future<void> _runTask(Future<void> Function(Stopwatch sw) body) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    final sw = Stopwatch()..start();
    try {
      await body(sw);
    } catch (e) {
      if (mounted) {
        setState(
          () => _status =
              'Error: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      sw.stop();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<DocumentModel> _savePdf(
    String fileName,
    Uint8List bytes,
    String opType,
    String summary,
    int ms,
  ) async {
    final user = ref.read(authProvider).user!;
    final inspected = await ref.read(pdfEngineProvider).inspectPdf(bytes);
    final doc = await ref
        .read(libraryRepoProvider)
        .importPdfBytes(
          userId: user.id,
          fileName: fileName,
          bytes: bytes,
          pageCount: inspected.pageCount,
          extractedText: inspected.extractedText,
        );
    await ref
        .read(libraryRepoProvider)
        .recordOperation(
          userId: user.id,
          documentId: doc.id,
          operationType: opType,
          inputSummary: summary,
          outputPath: doc.localPath,
          outputSize: bytes.length,
          durationMs: ms,
        );
    await ref
        .read(libraryRepoProvider)
        .recordAudit(
          user.id,
          user.username,
          opType,
          'DOCUMENT',
          doc.id,
          summary,
        );
    await ref.read(libraryProvider.notifier).reload();
    await _loadProData();
    return doc;
  }

  Future<void> _restoreCloudBackup(Map<String, dynamic> backup) async {
    final api = ref.read(apiClientProvider);
    if (!api.hasToken) {
      throw StateError('Sign in to the ReadNext backend to restore a backup.');
    }
    final backupId = backup['id'] as String?;
    if (backupId == null || backupId.isEmpty) {
      throw const FormatException('Cloud backup is missing its identifier.');
    }
    final fileName = backup['fileName'] as String? ?? 'restored_backup.pdf';
    final bytes = await api.getBytes(
      '/v1/pro/cloud-backups/$backupId/download',
    );
    final doc = await _savePdf(
      fileName,
      bytes,
      'BACKUP_RESTORE',
      'Restored cloud backup "$fileName"',
      0,
    );
    await ref
        .read(libraryRepoProvider)
        .updateDocument(
          doc.copyWith(
            clearDeleted: true,
            cloudBackedUp: true,
            cloudObjectKey: backupId,
          ),
        );
    await ref.read(libraryProvider.notifier).reload();
    if (mounted) {
      setState(() => _status = 'Restored "$fileName" to the library.');
    }
  }

  Future<void> _deleteCloudBackup(Map<String, dynamic> backup) async {
    final api = ref.read(apiClientProvider);
    if (!api.hasToken) {
      throw StateError('Sign in to the ReadNext backend to delete a backup.');
    }
    final backupId = backup['id'] as String?;
    if (backupId == null || backupId.isEmpty) {
      throw const FormatException('Cloud backup is missing its identifier.');
    }
    await api.deleteJson('/v1/pro/cloud-backups/$backupId');
    final userId = ref.read(authProvider).user!.id;
    final documentId = backup['documentId'] as String?;
    if (documentId != null) {
      final docs = await ref
          .read(libraryRepoProvider)
          .listDocuments(userId, limit: 1000);
      for (final doc in docs.where((item) => item.id == documentId)) {
        await ref
            .read(libraryRepoProvider)
            .updateDocument(
              doc.copyWith(cloudBackedUp: false, clearCloudObjectKey: true),
            );
      }
    }
    await _loadProData();
    if (mounted) setState(() => _status = 'Cloud backup deleted.');
  }

  Future<void> _saveFormPdf(Stopwatch sw, {required bool fillValues}) async {
    final document = _targetDoc;
    if (document == null) {
      throw StateError('Select a PDF before creating or filling a form.');
    }
    if (_formFields.isEmpty) {
      throw const FormatException('Add at least one form field.');
    }
    if (_formFields.length > document.pageCount * 20) {
      throw FormatException(
        'This PDF has ${document.pageCount} page(s); remove fields so each page has no more than 20.',
      );
    }
    if (fillValues) {
      for (final field in _formFields) {
        if (field.requiredField && field.ctrl.text.trim().isEmpty) {
          throw FormatException(
            'Required form field "${field.label}" cannot be empty.',
          );
        }
      }
    }

    final bytes = await LocalFileStorage.readBytes(
      document.storageKey,
      localPath: document.localPath,
    );
    if (bytes == null) throw StateError('PDF missing');
    final fields = [
      for (var index = 0; index < _formFields.length; index++)
        {
          'name': _formFields[index].name,
          'label': _formFields[index].label,
          'required': _formFields[index].requiredField,
          'page': index ~/ 20 + 1,
          'xRatio': 0.06,
          'yTopRatio': 0.033 + 0.038 * (index % 20),
          'wRatio': 0.85,
          'hRatio': 0.03,
        },
    ];
    final values = fillValues
        ? <String, String>{
            for (final field in _formFields)
              field.name: field.ctrl.text.trim(),
          }
        : <String, String>{};
    final output = await ref.read(pdfEngineProvider).createOrFillFormOnline(
      pdfBytes: bytes,
      fileName: document.fileName,
      fields: fields,
      values: values,
    );
    final action = fillValues ? 'FORM_FILL' : 'FORM_CREATE';
    await _savePdf(
      '${document.title}_${fillValues ? 'filled' : 'form_template'}.pdf',
      output,
      action,
      fillValues
          ? 'Validated and filled ${fields.length} PDF form fields'
          : 'Created an interactive PDF form with ${fields.length} fields',
      sw.elapsedMilliseconds,
    );
    if (mounted) {
      setState(
        () => _status = fillValues
            ? 'Validated and saved the filled PDF form.'
            : 'Created and saved the interactive PDF form template.',
      );
    }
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
      if (_compareRightDoc == null ||
          !docs.any((d) => d.id == _compareRightDoc!.id)) {
        _compareRightDoc = docs.length > 1 ? docs[1] : docs.first;
      }
    }

    if (!auth.isPro && _selected != ProModuleKind.collaboration) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ProUpgradePrompt(
          moduleTitle: 'Module ${_selected.moduleNumber}: ${_selected.title}',
          description:
              'Modules 36–50 are part of ReadNext Pro. Use the test payment flow in Settings to unlock all Pro features instantly without deleting any Free data.',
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
              .map(
                (m) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(m.icon, size: 16),
                    label: Text('${m.moduleNumber}. ${m.title}'),
                    selected: _selected == m,
                    onSelected: (_) => _selectModule(m),
                  ),
                ),
              )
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
            title: Text(
              '${m.moduleNumber}. ${m.title}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: const ProBadge(compact: true),
            onTap: () => _selectModule(m),
          );
        },
      ),
    );
  }

  Widget _buildWorkspace(
    BuildContext context,
    List<DocumentModel> docs,
    LibraryState lib,
  ) {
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
                  child: Text(
                    'Module ${_selected.moduleNumber} — ${_selected.title}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (ref.read(authProvider).isPro)
                  const ProBadge()
                else
                  const Chip(label: Text('Shared access')),
              ],
            ),
            const Divider(height: 24),
            if (needsDocPicker && docs.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: docs.any((d) => d.id == _targetDoc?.id)
                    ? _targetDoc?.id
                    : null,
                decoration: InputDecoration(
                  labelText: _selected == ProModuleKind.compare
                      ? 'Left / Base PDF'
                      : 'Target PDF',
                ),
                items: docs
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text('${d.title} (${d.pageCount}p)'),
                      ),
                    )
                    .toList(),
                onChanged: (id) => setState(
                  () => _targetDoc = docs.where((d) => d.id == id).firstOrNull,
                ),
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
                  color: _status!.startsWith('Error')
                      ? cs.errorContainer
                      : cs.primaryContainer.withValues(alpha: 0.45),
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

  Widget _buildModuleContent(
    BuildContext context,
    List<DocumentModel> docs,
    LibraryState lib,
  ) {
    final engine = ref.read(pdfEngineProvider);
    final auth = ref.read(authProvider);
    final user = auth.user!;
    final appearance = ref.watch(appearanceProvider);
    final api = ref.read(apiClientProvider);
    final enterpriseStatus = api.hasToken
        ? '${_enterpriseUsers.length} users'
        : 'Local Mode';
    final df = DateFormat('MMM d, HH:mm');

    switch (_selected) {
      case ProModuleKind.editor:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _editTextCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Text Overlay Content',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    min: 1,
                    max: (_targetDoc?.pageCount ?? 1).toDouble().clamp(1, 200),
                    divisions: (_targetDoc?.pageCount ?? 1) > 1
                        ? (_targetDoc!.pageCount - 1)
                        : null,
                    label: 'Page $_editPage',
                    value: _editPage.toDouble().clamp(
                      1,
                      (_targetDoc?.pageCount ?? 1).toDouble(),
                    ),
                    onChanged: (v) => setState(() => _editPage = v.round()),
                  ),
                ),
                Text('Page $_editPage'),
              ],
            ),
            Text(
              'Position X: ${(_editX * 100).round()}% • Y: ${(_editY * 100).round()}%',
            ),
            Slider(
              min: 0.05,
              max: 0.75,
              value: _editX,
              onChanged: (v) => setState(() => _editX = v),
            ),
            Slider(
              min: 0.05,
              max: 0.85,
              value: _editY,
              onChanged: (v) => setState(() => _editY = v),
            ),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('PDF missing');
                      final out = await engine.applyAdvancedTextEdit(
                        bytes,
                        pageNumber: _editPage,
                        text: _editTextCtrl.text.trim(),
                        xRatio: _editX,
                        yRatio: _editY,
                      );
                      await _savePdf(
                        '${_targetDoc!.title}_edited.pdf',
                        out,
                        'PRO_EDIT',
                        'Added text block on page $_editPage',
                        sw.elapsedMilliseconds,
                      );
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
            TextField(
              controller: _signerCtrl,
              decoration: const InputDecoration(labelText: 'Signer Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(labelText: 'Signing Reason'),
            ),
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
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) =>
                    setState(() => _sigStrokes.add(d.localPosition)),
                onPanUpdate: (d) {
                  if (d.localPosition.dx >= 0 &&
                      d.localPosition.dx <= 320 &&
                      d.localPosition.dy >= 0 &&
                      d.localPosition.dy <= 115) {
                    setState(() => _sigStrokes.add(d.localPosition));
                  }
                },
                onPanEnd: (_) => setState(() => _sigStrokes.add(null)),
                onPanCancel: () => setState(() => _sigStrokes.add(null)),
                child: CustomPaint(
                  size: const Size(320, 115),
                  painter: _SigPadPainter(_sigStrokes),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                TextButton(
                  onPressed: () => setState(() => _sigStrokes.clear()),
                  child: const Text('Clear Signature'),
                ),
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask((sw) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) throw Exception('PDF missing');
                          final sigPng = await _renderSignaturePng();
                          if (sigPng == null) {
                            throw const FormatException(
                              'Draw a signature before signing the PDF.',
                            );
                          }
                          final signed = await engine.applyDigitalSignature(
                            bytes,
                            fileName: _targetDoc!.fileName,
                            signerName: _signerCtrl.text.trim(),
                            reason: _reasonCtrl.text.trim(),
                            pageNumber: _targetDoc!.pageCount,
                            signaturePngBytes: sigPng,
                          );
                          await _savePdf(
                            '${_targetDoc!.title}_signed.pdf',
                            signed,
                            'DIGITAL_SIGN',
                            'Cryptographically signed by ${_signerCtrl.text.trim()}',
                            sw.elapsedMilliseconds,
                          );
                          setState(
                            () => _status =
                                'Cryptographically signed PDF saved using the configured server certificate.',
                          );
                        }),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Sign Last Page & Save'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask((_) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) throw Exception('PDF missing');
                          final response = await engine
                              .verifyDigitalSignaturesOnline(
                                pdfBytes: bytes,
                                fileName: _targetDoc!.fileName,
                              );
                          final data =
                              response['data'] as Map<String, dynamic>? ??
                              const {};
                          final signatures =
                              (data['signatures'] as List<dynamic>?) ??
                              const [];
                          final validCount = signatures
                              .where(
                                (signature) =>
                                    (signature
                                        as Map<
                                          String,
                                          dynamic
                                        >)['cryptographicallyValid'] ==
                                    true,
                              )
                              .length;
                          setState(() {
                            _status = data['hasSignatures'] != true
                                ? 'No embedded digital signatures were found.'
                                : '$validCount of ${signatures.length} signatures have valid cryptographic integrity; certificate trust is not checked.';
                          });
                        }),
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('Verify Signatures'),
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
                DropdownMenuItem(
                  value: 'hin',
                  child: Text('Hindi / हिन्दी (hin)'),
                ),
                DropdownMenuItem(
                  value: 'mar',
                  child: Text('Marathi / मराठी (mar)'),
                ),
                DropdownMenuItem(
                  value: 'eng+hin+mar',
                  child: Text('Multi-Language (English + Hindi + Marathi)'),
                ),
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
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) throw Exception('PDF missing');
                          final res = await engine.runSmartOcr(
                            bytes,
                            fileName: _targetDoc!.fileName,
                            language: _ocrLang,
                          );
                          if (res.text.isNotEmpty) {
                            await ref
                                .read(libraryRepoProvider)
                                .updateDocumentTextIndex(
                                  _targetDoc!.id,
                                  res.text,
                                  ocrLanguage: _ocrLang,
                                );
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
                          final files = await FilePicker.pickFiles(
                            type: FileType.image,
                          );
                          if (files.isEmpty) return;
                          final f = files.first;
                          final bytes = await f.readAsBytes();
                          final res = await engine.runSmartOcr(
                            bytes,
                            fileName: f.name,
                            language: _ocrLang,
                          );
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
                      if (mounted) {
                        messenger.showSnackBar(
                          const SnackBar(content: Text('OCR text copied')),
                        );
                      }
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
              onSelectionChanged: (s) =>
                  setState(() => _officeFormat = s.first),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('PDF missing');
                      final out = await engine.convertPdfToOffice(
                        bytes,
                        format: _officeFormat,
                      );
                      final fileName = '${_targetDoc!.title}.$_officeFormat';
                      final outPath = await LocalFileStorage.resolveExportPath(
                        fileName,
                      );
                      if (!kIsWeb) await File(outPath).writeAsBytes(out);
                      await ref
                          .read(libraryRepoProvider)
                          .recordOperation(
                            userId: user.id,
                            documentId: _targetDoc!.id,
                            operationType:
                                'PDF_TO_${_officeFormat.toUpperCase()}',
                            inputSummary:
                                'Converted ${_targetDoc!.title} to .$_officeFormat',
                            outputPath: outPath,
                            outputSize: out.length,
                            durationMs: sw.elapsedMilliseconds,
                          );
                      await ref.read(libraryProvider.notifier).reload();
                      try {
                        await SharePlus.instance.share(
                          ShareParams(
                            files: [
                              kIsWeb
                                  ? XFile.fromData(out, name: fileName)
                                  : XFile(outPath),
                            ],
                          ),
                        );
                      } catch (_) {}
                      setState(
                        () => _status =
                            'Converted to $fileName (${(out.length / 1024).toStringAsFixed(1)} KB).',
                      );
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
                initialValue: docs.any((d) => d.id == _compareRightDoc?.id)
                    ? _compareRightDoc?.id
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Right / Comparison PDF',
                ),
                items: docs
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text('${d.title} (${d.pageCount}p)'),
                      ),
                    )
                    .toList(),
                onChanged: (id) => setState(
                  () => _compareRightDoc = docs
                      .where((d) => d.id == id)
                      .firstOrNull,
                ),
              ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null || _compareRightDoc == null
                  ? null
                  : () => _runTask((sw) async {
                      final left = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      final right = await LocalFileStorage.readBytes(
                        _compareRightDoc!.storageKey,
                        localPath: _compareRightDoc!.localPath,
                      );
                      if (left == null || right == null) {
                        throw Exception('Both PDFs must be available locally.');
                      }
                      final res = await engine.comparePdfs(left, right);
                      setState(() {
                        _compareResult = res;
                        _status =
                            'Compared ${res.leftPages} vs ${res.rightPages} pages — ${res.changedPages} page(s) differ.';
                      });
                    }),
              icon: const Icon(Icons.compare_rounded),
              label: const Text('Compare Two PDFs'),
            ),
            if (_compareResult != null) ...[
              const SizedBox(height: 14),
              ..._compareResult!.diffs.map(
                (d) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      d.identical
                          ? Icons.check_circle_outline
                          : Icons.difference_outlined,
                      color: d.identical ? Colors.green : Colors.orange,
                    ),
                    title: Text(
                      'Page ${d.pageNumber}: ${d.identical ? 'Identical' : '+${d.addedLines} / -${d.removedLines} lines'}',
                    ),
                    subtitle: Text(
                      'Left: ${d.leftPreview}\nRight: ${d.rightPreview}',
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ],
        );

      case ProModuleKind.repair:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pick any PDF from disk or library to diagnose and rebuild its cross-reference structure:',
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
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) throw Exception('PDF missing');
                          final res = await engine.repairPdf(bytes);
                          if (res.repaired && res.bytes != null) {
                            await _savePdf(
                              '${_targetDoc!.title}_repaired.pdf',
                              res.bytes!,
                              'REPAIR_PDF',
                              res.message,
                              sw.elapsedMilliseconds,
                            );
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
                          final files = await FilePicker.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['pdf'],
                          );
                          if (files.isEmpty) return;
                          final f = files.first;
                          final bytes = await f.readAsBytes();
                          final res = await engine.repairPdf(bytes);
                          if (res.repaired && res.bytes != null) {
                            await _savePdf(
                              'repaired_${f.name}',
                              res.bytes!,
                              'REPAIR_PDF',
                              res.message,
                              sw.elapsedMilliseconds,
                            );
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
                  .map(
                    (d) => FilterChip(
                      label: Text(d.title),
                      selected: _batchDocIds.contains(d.id),
                      onSelected: (v) => setState(
                        () => v
                            ? _batchDocIds.add(d.id)
                            : _batchDocIds.remove(d.id),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _batchOp,
              decoration: const InputDecoration(labelText: 'Batch Operation'),
              items: const [
                DropdownMenuItem(
                  value: 'watermark',
                  child: Text('Apply "CONFIDENTIAL" Watermark'),
                ),
                DropdownMenuItem(
                  value: 'compress',
                  child: Text('Compress PDFs (Balanced)'),
                ),
                DropdownMenuItem(
                  value: 'numbers',
                  child: Text('Add Page Numbers'),
                ),
                DropdownMenuItem(
                  value: 'docx',
                  child: Text('Convert to Word (.docx)'),
                ),
              ],
              onChanged: (v) => setState(() => _batchOp = v ?? 'watermark'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _busy || _batchDocIds.isEmpty
                  ? null
                  : () => _runTask((sw) async {
                      _batchReport.clear();
                      final selectedDocs = docs
                          .where((d) => _batchDocIds.contains(d.id))
                          .toList();
                      for (int i = 0; i < selectedDocs.length; i++) {
                        final d = selectedDocs[i];
                        try {
                          final b = await LocalFileStorage.readBytes(
                            d.storageKey,
                            localPath: d.localPath,
                          );
                          if (b == null) throw Exception('File bytes missing');
                          if (_batchOp == 'watermark') {
                            final out = await engine.addWatermark(
                              b,
                              text: 'CONFIDENTIAL',
                            );
                            await _savePdf(
                              '${d.title}_wm.pdf',
                              out,
                              'BATCH_WATERMARK',
                              'Batch watermarked ${d.title}',
                              0,
                            );
                          } else if (_batchOp == 'compress') {
                            final out = await engine.compressPdf(b);
                            await _savePdf(
                              '${d.title}_comp.pdf',
                              out,
                              'BATCH_COMPRESS',
                              'Batch compressed ${d.title}',
                              0,
                            );
                          } else if (_batchOp == 'numbers') {
                            final out = await engine
                                .addPageNumbersAndHeaderFooter(b);
                            await _savePdf(
                              '${d.title}_num.pdf',
                              out,
                              'BATCH_NUMBERS',
                              'Batch numbered ${d.title}',
                              0,
                            );
                          } else {
                            final out = await engine.convertPdfToOffice(
                              b,
                              format: 'docx',
                            );
                            final p = await LocalFileStorage.resolveExportPath(
                              '${d.title}.docx',
                            );
                            if (!kIsWeb) await File(p).writeAsBytes(out);
                          }
                          _batchReport.add('SUCCESS: ${d.title}');
                        } catch (e) {
                          _batchReport.add('FAILED: ${d.title} ($e)');
                        }
                        setState(
                          () => _batchProgress = (i + 1) / selectedDocs.length,
                        );
                      }
                      setState(
                        () => _status =
                            'Batch complete: ${selectedDocs.length} file(s) processed.',
                      );
                    }),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('Run Batch (${_batchDocIds.length} files)'),
            ),
            if (_batchProgress > 0) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _batchProgress),
            ],
            ..._batchReport.map(
              (r) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r, style: const TextStyle(fontSize: 12.5)),
              ),
            ),
          ],
        );

      case ProModuleKind.forms:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newFieldNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'New Form Field Label',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Required'),
                  selected: _newFieldRequired,
                  onSelected: (v) => setState(() => _newFieldRequired = v),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    final lbl = _newFieldNameCtrl.text.trim();
                    if (lbl.isEmpty) {
                      setState(
                        () => _status = 'Enter a label before adding a field.',
                      );
                      return;
                    }
                    final normalized = lbl
                        .toLowerCase()
                        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
                        .replaceAll(RegExp(r'^_+|_+$'), '');
                    final name = normalized.isEmpty
                        ? 'field_${_formFields.length + 1}'
                        : RegExp(r'^[a-z_]').hasMatch(normalized)
                        ? normalized
                        : 'field_$normalized';
                    if (_formFields.any((field) => field.name == name)) {
                      setState(
                        () => _status = 'Form field names must be unique.',
                      );
                      return;
                    }
                    setState(() {
                      _formFields.add((
                        name: name,
                        label: lbl,
                        requiredField: _newFieldRequired,
                        ctrl: TextEditingController(),
                      ));
                      _newFieldNameCtrl.clear();
                      _status = 'Added "$lbl" to the form.';
                    });
                  },
                  child: const Text('Add Field'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._formFields.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: f.ctrl,
                        decoration: InputDecoration(
                          labelText:
                              '${f.label}${f.requiredField ? ' *' : ''}',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove ${f.label}',
                      onPressed: () => setState(() {
                        _formFields.remove(f);
                        f.ctrl.dispose();
                      }),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask(
                          (sw) => _saveFormPdf(sw, fillValues: false),
                        ),
                  icon: const Icon(Icons.dynamic_form_outlined),
                  label: const Text('Create Interactive Form PDF'),
                ),
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null
                      ? null
                      : () => _runTask(
                          (sw) => _saveFormPdf(sw, fillValues: true),
                        ),
                  icon: const Icon(Icons.check_box_outlined),
                  label: const Text('Validate & Save Filled Form PDF'),
                ),
              ],
            ),
          ],
        );

      case ProModuleKind.redact:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add permanent opaque redaction regions (flattens page raster so original text cannot be recovered):',
            ),
            const SizedBox(height: 10),
            Text(
              'Page $_redactPage • X=${(_redactX * 100).round()}% Y=${(_redactY * 100).round()}% W=${(_redactW * 100).round()}% H=${(_redactH * 100).round()}%',
            ),
            Slider(
              min: 1,
              max: (_targetDoc?.pageCount ?? 1).toDouble().clamp(1, 200),
              value: _redactPage.toDouble().clamp(
                1,
                (_targetDoc?.pageCount ?? 1).toDouble(),
              ),
              onChanged: (v) => setState(() => _redactPage = v.round()),
            ),
            Slider(
              min: 0.0,
              max: 0.85,
              value: _redactX,
              onChanged: (v) => setState(() => _redactX = v),
            ),
            Slider(
              min: 0.0,
              max: 0.85,
              value: _redactY,
              onChanged: (v) => setState(() => _redactY = v),
            ),
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(
                    () => _redactBoxes.add((
                      pageNumber: _redactPage,
                      x: _redactX,
                      y: _redactY,
                      w: _redactW,
                      h: _redactH,
                    )),
                  ),
                  icon: const Icon(Icons.add_box_outlined),
                  label: Text('Add Redaction Box (${_redactBoxes.length})'),
                ),
                ElevatedButton.icon(
                  onPressed: _busy || _targetDoc == null || _redactBoxes.isEmpty
                      ? null
                      : () => _runTask((sw) async {
                          final bytes = await LocalFileStorage.readBytes(
                            _targetDoc!.storageKey,
                            localPath: _targetDoc!.localPath,
                          );
                          if (bytes == null) throw Exception('PDF missing');
                          final out = await engine.applyPermanentRedactions(
                            bytes,
                            _redactBoxes,
                          );
                          await _savePdf(
                            '${_targetDoc!.title}_redacted.pdf',
                            out,
                            'REDACT_PRO',
                            'Permanently redacted ${_redactBoxes.length} region(s)',
                            sw.elapsedMilliseconds,
                          );
                          _redactBoxes.clear();
                          setState(
                            () => _status =
                                'Redacted PDF saved. Redacted text streams permanently scrubbed.',
                          );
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
            Slider(
              min: 0,
              max: 54,
              value: _advMargin,
              onChanged: (v) => setState(() => _advMargin = v),
            ),
            ElevatedButton.icon(
              onPressed: _busy || _targetDoc == null
                  ? null
                  : () => _runTask((sw) async {
                      final bytes = await LocalFileStorage.readBytes(
                        _targetDoc!.storageKey,
                        localPath: _targetDoc!.localPath,
                      );
                      if (bytes == null) throw Exception('PDF missing');
                      final out = await engine.exportWithLayoutAndFormValues(
                        bytes,
                        pageSize: _advPageSize,
                        margin: _advMargin,
                      );
                      await _savePdf(
                        '${_targetDoc!.title}_$_advPageSize.pdf',
                        out,
                        'ADV_CONVERT',
                        'Re-formatted to $_advPageSize (margin=${_advMargin.round()})',
                        sw.elapsedMilliseconds,
                      );
                      setState(
                        () => _status =
                            'Converted PDF with custom $_advPageSize layout.',
                      );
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
            Text(
              'Workspaces (${_workspaces.length})',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _wsNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Workspace Name',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _wsDescCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _runTask((_) async {
                    final name = _wsNameCtrl.text.trim();
                    if (name.isEmpty) {
                      throw const FormatException(
                        'Workspace name is required.',
                      );
                    }
                    final api = ref.read(apiClientProvider);
                    if (api.hasToken) {
                      await api.postJson('/v1/pro/workspaces', {
                        'name': name,
                        'description': _wsDescCtrl.text.trim(),
                      });
                    } else {
                      await ref
                          .read(libraryRepoProvider)
                          .createWorkspace(user.id, name, _wsDescCtrl.text);
                    }
                    _wsNameCtrl.clear();
                    _wsDescCtrl.clear();
                    await _loadProData();
                  }),
                  child: const Text('Create'),
                ),
              ],
            ),
            ..._workspaces.map(
              (w) => ListTile(
                leading: const Icon(Icons.workspaces_outlined),
                title: Text(w.name),
                subtitle: Text(
                  '${w.description ?? ''} • Quota: ${w.storageLimitMb} MB',
                ),
              ),
            ),
            const Divider(height: 24),
            Text(
              'Explicit Cloud Backup (User-Controlled — never silent)',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (docs.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: docs
                    .map(
                      (d) => ActionChip(
                        avatar: const Icon(
                          Icons.cloud_upload_outlined,
                          size: 17,
                        ),
                        label: Text('Backup "${d.title}"'),
                        onPressed: () => _runTask((sw) async {
                          final api = ref.read(apiClientProvider);
                          if (!api.hasToken) {
                            throw Exception(
                              'Sign in with online Spring Boot backend to upload cloud backup.',
                            );
                          }
                          final bytes = await LocalFileStorage.readBytes(
                            d.storageKey,
                            localPath: d.localPath,
                          );
                          if (bytes == null) {
                            throw Exception('Local PDF missing');
                          }
                          final response = await api.postMultipartJson(
                            '/v1/pro/cloud-backups/${d.id}',
                            files: [
                              (
                                field: 'file',
                                fileName: d.fileName,
                                bytes: bytes,
                              ),
                            ],
                            fields: {
                              if (d.checksum != null) 'checksum': d.checksum!,
                            },
                          );
                          final backupId =
                              (response['data'] as Map<String, dynamic>?)?['id']
                                  as String?;
                          await ref
                              .read(libraryRepoProvider)
                              .updateDocument(
                                d.copyWith(
                                  cloudBackedUp: true,
                                  cloudObjectKey: backupId,
                                ),
                              );
                          await _loadProData();
                          setState(
                            () => _status =
                                'Explicit cloud backup uploaded for "${d.title}".',
                          );
                        }),
                      ),
                    )
                    .toList(),
              ),
            ..._cloudBackups.map(
              (b) => ListTile(
                leading: const Icon(Icons.cloud_done_rounded),
                title: Text(b['fileName']?.toString() ?? 'Backup'),
                subtitle: Text(
                  '${((b['fileSize'] as num? ?? 0) / 1024).toStringAsFixed(1)} KB',
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Restore backup',
                      onPressed: _busy
                          ? null
                          : () => _runTask((_) => _restoreCloudBackup(b)),
                      icon: const Icon(Icons.download_rounded),
                    ),
                    IconButton(
                      tooltip: 'Delete cloud backup',
                      onPressed: _busy
                          ? null
                          : () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Delete cloud backup?'),
                                  content: Text(
                                    'This removes the remote backup of "${b['fileName'] ?? 'this file'}". The local document is kept.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Delete backup'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true && mounted) {
                                await _runTask((_) => _deleteCloudBackup(b));
                              }
                            },
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case ProModuleKind.collaboration:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (auth.isPro)
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _shareUsernameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Collaborator Username',
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _targetDoc == null
                        ? null
                        : () => _runTask((_) async {
                            final username = _shareUsernameCtrl.text.trim();
                            if (username.isEmpty) {
                              throw const FormatException(
                                'Collaborator username is required.',
                              );
                            }
                            final api = ref.read(apiClientProvider);
                            if (api.hasToken) {
                              final bytes = await LocalFileStorage.readBytes(
                                _targetDoc!.storageKey,
                                localPath: _targetDoc!.localPath,
                              );
                              if (bytes == null) {
                                throw StateError('Local PDF is missing.');
                              }
                              final backupResponse = await api
                                  .postMultipartJson(
                                    '/v1/pro/cloud-backups/${_targetDoc!.id}',
                                    files: [
                                      (
                                        field: 'file',
                                        fileName: _targetDoc!.fileName,
                                        bytes: bytes,
                                      ),
                                    ],
                                    fields: {
                                      if (_targetDoc!.checksum != null)
                                        'checksum': _targetDoc!.checksum!,
                                    },
                                  );
                              final backupId =
                                  (backupResponse['data']
                                          as Map<String, dynamic>?)?['id']
                                      as String?;
                              await ref
                                  .read(libraryRepoProvider)
                                  .updateDocument(
                                    _targetDoc!.copyWith(
                                      cloudBackedUp: true,
                                      cloudObjectKey: backupId,
                                    ),
                                  );
                              await api.postJson('/v1/pro/collaborations', {
                                'documentId': _targetDoc!.id,
                                'sharedWithUsername': username,
                                'permission': 'VIEW',
                              });
                            } else {
                              await ref
                                  .read(libraryRepoProvider)
                                  .addCollaboration(
                                    user.id,
                                    documentId: _targetDoc!.id,
                                    username: username,
                                    permission: 'VIEW',
                                  );
                            }
                            _shareUsernameCtrl.clear();
                            await _loadProData();
                          }),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Grant Access'),
                  ),
                ],
              )
            else
              const Text(
                'Incoming shared PDFs are available with a Free account.',
              ),
            if (auth.isPro)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Shared PDFs are view/download-only. Comments, edits, and workspace membership are not supported.',
                ),
              ),
            const Divider(height: 22),
            if (_collaborations.isEmpty)
              const Text('No active collaborations.')
            else
              ..._collaborations.map(
                (c) => ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(
                    c.ownerId == user.id
                        ? '@${c.sharedWithUsername} • ${c.permission}'
                        : 'Shared by owner • ${c.permission}',
                  ),
                  trailing: c.ownerId != user.id
                      ? c.documentId == null || !api.hasToken
                            ? null
                            : IconButton(
                                tooltip: 'Download shared PDF to library',
                                icon: const Icon(Icons.download_outlined),
                                onPressed: _busy
                                    ? null
                                    : () => _runTask((sw) async {
                                        final api = ref.read(apiClientProvider);
                                        final bytes = await api.getBytes(
                                          '/v1/pro/collaborations/${c.id}/download',
                                        );
                                        await _savePdf(
                                          'shared_${c.documentId}.pdf',
                                          bytes,
                                          'SHARED_DOCUMENT_IMPORT',
                                          'Imported PDF shared by ${c.ownerId}',
                                          sw.elapsedMilliseconds,
                                        );
                                        if (mounted) {
                                          setState(
                                            () => _status =
                                                'Shared PDF downloaded to your library.',
                                          );
                                        }
                                      }),
                              )
                      : IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => _runTask((_) async {
                            final api = ref.read(apiClientProvider);
                            if (api.hasToken) {
                              await api.deleteJson(
                                '/v1/pro/collaborations/${c.id}',
                              );
                            } else {
                              await ref
                                  .read(libraryRepoProvider)
                                  .revokeCollaboration(c.id);
                            }
                            await _loadProData();
                          }),
                        ),
                ),
              ),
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
                Chip(
                  label: Text(
                    'Total Pages: ${docs.fold<int>(0, (a, d) => a + d.pageCount)}',
                  ),
                ),
                Chip(
                  label: Text(
                    'Favorites: ${docs.where((d) => d.isFavorite).length}',
                  ),
                ),
                Chip(label: Text('Operations: ${lib.operations.length}')),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 220,
              child: keys.isEmpty
                  ? const Center(
                      child: Text(
                        'Perform PDF operations to visualize analytics.',
                      ),
                    )
                  : BarChart(
                      BarChartData(
                        barGroups: List.generate(
                          keys.length,
                          (i) => BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: counts[keys[i]]!.toDouble(),
                                width: 18,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                        ),
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= keys.length) {
                                  return const SizedBox.shrink();
                                }
                                final lbl = keys[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    lbl.length > 7 ? lbl.substring(0, 7) : lbl,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                );
                              },
                            ),
                          ),
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        );

      case ProModuleKind.customization:
        const accents = [
          Color(0xFF1D4ED8),
          Color(0xFF7C3AED),
          Color(0xFF059669),
          Color(0xFFDC2626),
          Color(0xFFD97706),
          Color(0xFF0F766E),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Custom Accent Palette',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              children: accents
                  .map(
                    (c) => InkWell(
                      onTap: () => ref
                          .read(appearanceProvider.notifier)
                          .setCustomAccent(c),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: c,
                        child: appearance.customSeedColor == c
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            Text(
              'Typography Scale: ${appearance.fontScale.toStringAsFixed(2)}x',
            ),
            Slider(
              min: 0.85,
              max: 1.20,
              value: appearance.fontScale,
              onChanged: (v) =>
                  ref.read(appearanceProvider.notifier).setFontScale(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Compact Dashboard Layout'),
              value: appearance.compactDashboard,
              onChanged: (v) =>
                  ref.read(appearanceProvider.notifier).setCompactDashboard(v),
            ),
          ],
        );

      case ProModuleKind.enterprise:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'RBAC & Enterprise Directory ($enterpriseStatus)',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (_enterpriseUsers.isEmpty)
              Text(
                !api.hasToken
                    ? 'Active User: @${user.username} • Role: ${user.role} • Plan: ${user.plan}. Connect the backend to administer users.'
                    : user.isAdmin
                    ? 'No enterprise users were returned by the backend.'
                    : 'Enterprise administrator role is required to view and manage users.',
              )
            else
              ..._enterpriseUsers.map(
                (u) => ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: Text('${u['displayName']} (@${u['username']})'),
                  subtitle: Text('Role: ${u['role']} • Plan: ${u['plan']}'),
                  trailing: u['id'] == user.id
                      ? null
                      : PopupMenuButton<String>(
                          tooltip: 'Manage user',
                          onSelected: (selection) => _runTask((_) async {
                            final currentRole = u['role'] as String? ?? 'USER';
                            final currentPlan = u['plan'] as String? ?? 'FREE';
                            final isRoleChange = selection.startsWith('role:');
                            await api.putJson(
                              '/v1/pro/enterprise/users/${u['id']}',
                              {
                                'role': isRoleChange
                                    ? selection.substring(5)
                                    : currentRole,
                                'plan': isRoleChange
                                    ? currentPlan
                                    : selection.substring(5),
                              },
                            );
                            await _loadProData();
                          }),
                          itemBuilder: (context) => [
                            for (final role in [
                              'USER',
                              'ADMIN',
                              'ENTERPRISE_ADMIN',
                            ])
                              PopupMenuItem(
                                value: 'role:$role',
                                child: Text('Set role: $role'),
                              ),
                            for (final plan in ['FREE', 'PRO'])
                              PopupMenuItem(
                                value: 'plan:$plan',
                                child: Text('Set plan: $plan'),
                              ),
                          ],
                        ),
                ),
              ),
            const Divider(height: 22),
            Text(
              'Audit Trail (${_auditLogs.length})',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (_auditLogs.isEmpty)
              Text(
                api.hasToken && !user.isAdmin
                    ? 'Enterprise administrator role is required to view audit logs.'
                    : 'No audit events recorded yet.',
              )
            else
              ..._auditLogs
                  .take(20)
                  .map(
                    (a) => ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                      ),
                      title: Text('${a['action']} • ${a['details'] ?? ''}'),
                      subtitle: Text(
                        'By ${a['actor_username']} • ${df.format(DateTime.fromMillisecondsSinceEpoch(a['created_at'] as int))}',
                      ),
                    ),
                  ),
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
