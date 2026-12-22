import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/pdf_engine_service.dart';
import '../../../services/file_service.dart';
import '../../../state/backend_providers.dart';
import 'tool_common.dart';

class _FieldEntry {
  final TextEditingController name;
  final TextEditingController value;
  bool required = false;
  _FieldEntry()
    : name = TextEditingController(),
      value = TextEditingController();
  void dispose() {
    name.dispose();
    value.dispose();
  }
}

class FormsToolView extends ConsumerStatefulWidget {
  const FormsToolView({super.key});

  @override
  ConsumerState<FormsToolView> createState() => _FormsToolViewState();
}

class _FormsToolViewState extends ConsumerState<FormsToolView> {
  final _engine = PdfEngineService();
  final List<_FieldEntry> _fields = [];
  String? _path;
  Uint8List? _bytes;
  int _pageCount = 0;
  String _pageSize = 'a4';
  double _margin = 18;
  bool _createInteractiveAcroForm = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _addField();
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  void _addField() {
    _fields.add(_FieldEntry());
    if (mounted) setState(() {});
  }

  void _removeField(int index) {
    _fields.removeAt(index).dispose();
    if (mounted) setState(() {});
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

  Future<void> _exportFormJson() async {
    final values = <String, dynamic>{};
    for (final field in _fields) {
      final name = field.name.text.trim();
      if (name.isNotEmpty) {
        values[name] = {
          'value': field.value.text.trim(),
          'required': field.required,
        };
      }
    }
    if (values.isEmpty) {
      showToolSnack(context, 'Add at least one field first.', isError: true);
      return;
    }
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(values)));
    await saveToolOutput(
      ref: ref,
      context: context,
      bytes: jsonBytes,
      fileName:
          '${FileService.getFileName(_path ?? 'Form').replaceAll('.pdf', '')}_FormData.json',
      extension: 'json',
      mimeType: 'application/json',
      operation: 'Save Form Data',
      title: 'Exported form data (${values.length} fields)',
      detail: values.keys.join(', '),
    );
  }

  Future<void> _apply() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final values = <String, String>{};
    final acroFields = <Map<String, Object?>>[];
    int idx = 0;
    for (final field in _fields) {
      final name = field.name.text.trim();
      final value = field.value.text.trim();
      if (name.isNotEmpty) {
        values[name] = value;
        acroFields.add({
          'name': name
              .replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_')
              .replaceFirst(RegExp(r'^[^A-Za-z_]'), 'f_'),
          'label': name,
          'required': field.required,
          'page': 1,
          'xRatio': 0.08,
          'yTopRatio': (0.12 + idx * 0.07).clamp(0.05, 0.85),
          'wRatio': 0.72,
          'hRatio': 0.05,
        });
        idx++;
      }
    }
    if (values.isEmpty) {
      showToolSnack(
        context,
        'Add at least one field name (for example "Full Name") and its value.',
        isError: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      Uint8List result;
      String mode = 'Flattened PDF';
      if (_createInteractiveAcroForm && ref.read(apiClientProvider).hasToken) {
        final safeValues = <String, String>{
          for (int i = 0; i < acroFields.length; i++)
            acroFields[i]['name'] as String: _fields[i].value.text.trim(),
        };
        result = await ref.read(pdfEngineProvider).createOrFillFormOnline(
              pdfBytes: bytes,
              fileName: FileService.getFileName(_path ?? 'Document.pdf'),
              fields: acroFields,
              values: safeValues,
            );
        mode = 'Interactive AcroForm PDF';
      } else {
        result = await _engine.exportWithLayoutAndFormValues(
          bytes,
          pageSize: _pageSize,
          margin: _margin,
          formValues: values,
        );
      }
      if (!mounted) return;
      await saveToolOutput(
        ref: ref,
        context: context,
        bytes: result,
        fileName:
            '${FileService.getFileName(_path ?? 'Document.pdf').replaceAll('.pdf', '')}_Filled.pdf',
        extension: 'pdf',
        mimeType: 'application/pdf',
        operation: 'Form Fill & Create Forms',
        title: 'Filled ${values.length} field(s) ($mode) on ${FileService.getFileName(_path!)}',
        detail:
            '${values.entries.map((e) => '${e.key}: ${e.value}').join(' · ')} · ${_pageSize.toUpperCase()} · margin ${_margin.round()} pt',
      );
    } catch (e) {
      if (mounted) {
        showToolSnack(context, 'Form export failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ToolScaffold(
      title: 'Form Fill & Create Forms',
      subtitle:
          'Build form fields, fill in values and flatten them into a clean, print-ready PDF page layout.',
      icon: Icons.fact_check_outlined,
      accent: const Color(0xFF0F766E),
      children: [
        ToolFilePickerCard(
          fileName: _path == null ? null : FileService.getFileName(_path!),
          meta: _path == null ? null : '$_pageCount page(s) · $_path',
          placeholder: 'Choose a PDF form or document to fill',
          buttonLabel: 'Select PDF',
          icon: Icons.fact_check_outlined,
          accent: const Color(0xFF0F766E),
          enabled: !_busy,
          onPick: _pickPdf,
        ),
        if (_bytes != null) ...[
          ToolSectionCard(
            title: 'Form fields (${_fields.length})',
            icon: Icons.dynamic_form_outlined,
            trailing: TextButton.icon(
              onPressed: _busy ? null : _addField,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add field'),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _fields.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: TextField(
                            key: Key('form_field_name_$i'),
                            controller: _fields[i].name,
                            enabled: !_busy,
                            decoration: InputDecoration(
                              labelText: 'Field ${i + 1} name',
                              hintText: 'e.g. Full Name',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 5,
                          child: TextField(
                            key: Key('form_field_value_$i'),
                            controller: _fields[i].value,
                            enabled: !_busy,
                            decoration: const InputDecoration(
                              labelText: 'Value',
                              hintText: 'e.g. Aarav Sharma',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove field',
                          onPressed: _busy || _fields.length <= 1
                              ? null
                              : () => _removeField(i),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),
                  ),
                if (_fields.length == 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Tip: add as many fields as you need — each name/value pair is stamped into the flattened PDF form summary.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ToolSectionCard(
            title: 'Output layout',
            icon: Icons.aspect_ratio_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final size in const [
                      ('a4', 'A4'),
                      ('letter', 'Letter'),
                      ('legal', 'Legal'),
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
                const SizedBox(height: 10),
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
              ],
            ),
          ),
          ToolPrimaryButton(
            icon: Icons.fact_check_outlined,
            color: const Color(0xFF0F766E),
            label: 'Fill & Save PDF',
            busy: _busy,
            onPressed: _apply,
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Create interactive AcroForm fields (when online)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Embeds fillable PDF form fields when connected to ReadNext Server; flattens cleanly offline.',
              style: TextStyle(fontSize: 11),
            ),
            value: _createInteractiveAcroForm,
            onChanged: _busy
                ? null
                : (v) => setState(() => _createInteractiveAcroForm = v),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _exportFormJson,
            icon: const Icon(Icons.data_object_rounded, size: 18),
            label: const Text('Save Form Data (.json)'),
          ),
        ],
      ],
    );
  }
}
