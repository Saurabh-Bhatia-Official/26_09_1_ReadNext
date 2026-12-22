import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../state/annotation_provider.dart';
import '../../../state/document_provider.dart';
import '../../../state/settings_provider.dart';
import '../dialogs/signature_pad_dialog.dart';

class AnnotationRibbon extends ConsumerWidget {
  const AnnotationRibbon({super.key});

  bool _usesInkPalette(AnnotationTool tool) {
    return tool == AnnotationTool.ink ||
        tool == AnnotationTool.rectangle ||
        tool == AnnotationTool.circle ||
        tool == AnnotationTool.line ||
        tool == AnnotationTool.arrow ||
        tool == AnnotationTool.underline ||
        tool == AnnotationTool.strikethrough;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final annoState = ref.watch(annotationProvider);
    final docState = ref.watch(documentProvider);
    final theme = Theme.of(context);
    final notifier = ref.read(annotationProvider.notifier);

    if (!settings.isAnnotationRibbonOpen || !docState.hasDocument) {
      return const SizedBox.shrink();
    }

    final palette = _usesInkPalette(annoState.activeTool)
        ? AppConstants.inkColors
        : AppConstants.highlightColors;

    final compactSliderTheme = SliderTheme.of(context).copyWith(
      trackHeight: 3,
      thumbShape: const RoundSliderThumbShape(
        enabledThumbRadius: 5.5,
        elevation: 2,
      ),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
      showValueIndicator: ShowValueIndicator.never,
    );

    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.appBarTheme.backgroundColor ?? theme.colorScheme.surface,
            Color.lerp(
              theme.appBarTheme.backgroundColor ?? theme.colorScheme.surface,
              theme.colorScheme.primary,
              0.06,
            )!,
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: theme.dividerTheme.color ?? Colors.grey.shade300,
          ),
        ),
      ),
      child: Scrollbar(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Select Tool
              _toolBtn(
                ref,
                AnnotationTool.select,
                Icons.pan_tool_outlined,
                'Select / Hand',
              ),

              const VerticalDivider(width: 12, indent: 10, endIndent: 10),

              // Markup Tools
              _toolBtn(
                ref,
                AnnotationTool.highlight,
                Icons.highlight_outlined,
                'Highlight',
              ),
              _toolBtn(
                ref,
                AnnotationTool.underline,
                Icons.format_underlined,
                'Underline',
              ),
              _toolBtn(
                ref,
                AnnotationTool.strikethrough,
                Icons.format_strikethrough,
                'Strikethrough',
              ),
              _toolBtn(
                ref,
                AnnotationTool.textBox,
                Icons.text_fields,
                'Text Box',
              ),
              _toolBtn(ref, AnnotationTool.ink, Icons.edit, 'Freehand Pen'),
              _toolBtn(
                ref,
                AnnotationTool.stickyNote,
                Icons.note_outlined,
                'Sticky Note',
              ),

              const VerticalDivider(width: 12, indent: 10, endIndent: 10),

              // Shapes & Stamps
              _toolBtn(
                ref,
                AnnotationTool.rectangle,
                Icons.crop_square,
                'Rectangle',
              ),
              _toolBtn(
                ref,
                AnnotationTool.circle,
                Icons.radio_button_unchecked,
                'Circle',
              ),
              _toolBtn(
                ref,
                AnnotationTool.line,
                Icons.horizontal_rule_rounded,
                'Line',
              ),
              _toolBtn(ref, AnnotationTool.arrow, Icons.arrow_forward, 'Arrow'),
              _toolBtn(
                ref,
                AnnotationTool.eraser,
                Icons.cleaning_services_outlined,
                'Eraser (drag or tap to remove)',
              ),
              _toolBtn(
                ref,
                AnnotationTool.stamp,
                Icons.approval,
                'Stamp (${annoState.stampText})',
                onTap: () async {
                  final chosen = await _pickStampText(
                    context,
                    annoState.stampText,
                  );
                  if (chosen != null) {
                    notifier.setStampText(chosen);
                  }
                  notifier.setTool(AnnotationTool.stamp);
                },
              ),

              // Digital Signature Pad Trigger
              _toolBtn(
                ref,
                AnnotationTool.signature,
                Icons.draw_outlined,
                'Digital Signature',
                onTap: () async {
                  final points = await SignaturePadDialog.show(context);
                  if (points != null && points.isNotEmpty) {
                    notifier.setTool(AnnotationTool.signature);
                  }
                },
              ),

              const VerticalDivider(width: 12, indent: 10, endIndent: 10),

              // Colour Palette – adapts to the active tool
              ...palette.map((c) {
                final isSelected =
                    annoState.selectedColor.toARGB32() == c.toARGB32();
                return Tooltip(
                  message: 'Colour',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => notifier.setColor(c),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        width: isSelected ? 24 : 20,
                        height: isSelected ? 24 : 20,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface.withValues(
                                    alpha: 0.35,
                                  ),
                            width: isSelected ? 2.5 : 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: theme.colorScheme.primary.withValues(
                                      alpha: 0.4,
                                    ),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                        child: isSelected
                            ? Icon(
                                Icons.check,
                                size: 13,
                                color: c.computeLuminance() > 0.5
                                    ? Colors.black
                                    : Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                );
              }),

              const VerticalDivider(width: 14, indent: 10, endIndent: 10),

              // Stroke Width Slider
              Icon(
                Icons.line_weight,
                size: 15,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 84,
                child: SliderTheme(
                  data: compactSliderTheme,
                  child: Slider(
                    value: annoState.strokeWidth.clamp(1.0, 12.0),
                    min: 1,
                    max: 12,
                    divisions: 11,
                    onChanged: (v) => notifier.setStrokeWidth(v),
                  ),
                ),
              ),
              Text(
                '${annoState.strokeWidth.round()}px',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(width: 10),

              // Opacity Slider
              Icon(
                Icons.opacity,
                size: 15,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 84,
                child: SliderTheme(
                  data: compactSliderTheme,
                  child: Slider(
                    value: annoState.opacity.clamp(0.1, 1.0),
                    min: 0.1,
                    max: 1.0,
                    divisions: 9,
                    onChanged: (v) => notifier.setOpacity(v),
                  ),
                ),
              ),
              Text(
                '${(annoState.opacity * 100).round()}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),

              const VerticalDivider(width: 14, indent: 10, endIndent: 10),

              // Undo / Redo Buttons
              IconButton(
                icon: const Icon(Icons.undo, size: 18),
                tooltip: 'Undo (Ctrl+Z)',
                onPressed: annoState.canUndo ? () => notifier.undo() : null,
              ),
              IconButton(
                icon: const Icon(Icons.redo, size: 18),
                tooltip: 'Redo (Ctrl+Y)',
                onPressed: annoState.canRedo ? () => notifier.redo() : null,
              ),

              // Close Ribbon
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Close Ribbon',
                onPressed: () => ref
                    .read(settingsProvider.notifier)
                    .toggleAnnotationRibbon(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _pickStampText(BuildContext context, String current) async {
    final customCtrl = TextEditingController(text: current);
    const presets = ['APPROVED', 'SIGNED', 'CONFIDENTIAL', 'DRAFT', 'URGENT'];
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose Stamp Text'),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text(p),
                      onPressed: () => Navigator.pop(ctx, p),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: customCtrl,
                decoration: const InputDecoration(
                  labelText: 'Or enter custom stamp text',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final t = customCtrl.text.trim();
              Navigator.pop(ctx, t.isEmpty ? current : t);
            },
            child: const Text('Use Stamp'),
          ),
        ],
      ),
    );
    customCtrl.dispose();
    return chosen;
  }

  Widget _toolBtn(
    WidgetRef ref,
    AnnotationTool tool,
    IconData icon,
    String tooltip, {
    Future<void> Function()? onTap,
  }) {
    final activeTool = ref.watch(annotationProvider).activeTool;
    final isSelected = activeTool == tool;
    final theme = Theme.of(ref.context);

    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: isSelected ? theme.colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: IconButton(
            icon: Icon(icon, size: 19),
            color: isSelected ? theme.colorScheme.onPrimary : null,
            visualDensity: VisualDensity.compact,
            onPressed:
                onTap ??
                () => ref.read(annotationProvider.notifier).setTool(tool),
          ),
        ),
      ),
    );
  }
}
