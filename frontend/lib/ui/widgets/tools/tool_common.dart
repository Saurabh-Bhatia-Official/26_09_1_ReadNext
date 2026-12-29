import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/pdf_text_extractor.dart';
import '../../../services/activity_log_service.dart';
import '../../../services/file_service.dart';
import '../../../services/library_service.dart';
import '../../../services/pdf/pdf_security_service.dart';
import '../../../state/document_provider.dart';
import '../../../state/shell_nav_provider.dart';
import '../dialogs/password_prompt_dialog.dart';

/// Shows a consistent snack bar for tool results.
void showToolSnack(
  BuildContext context,
  String message, {
  bool isError = false,
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? const Color(0xFFB91C1C) : null,
        behavior: SnackBarBehavior.floating,
        action: action,
      ),
    );
}

/// Pure-Dart page count probe (never throws).
int readPdfPageCount(Uint8List bytes) {
  try {
    return PdfTextExtractor.parse(bytes).pageCount;
  } catch (_) {
    return 0;
  }
}

/// Opens a PDF in the main Viewer tab and returns to the shell, prompting
/// for a document password whenever the file is encrypted.
Future<bool> openPdfInViewer(
  BuildContext context,
  WidgetRef ref, {
  LibraryItem? item,
  PickedPdfFile? picked,
  String? path,
  Uint8List? bytes,
  String? name,
  bool switchToViewerTab = true,
}) async {
  final notifier = ref.read(documentProvider.notifier);
  final displayName =
      name ??
      picked?.name ??
      item?.title ??
      (path != null ? FileService.getFileName(path) : 'Document.pdf');

  String? password;
  for (int attempt = 0; attempt < 5; attempt++) {
    try {
      if (item != null) {
        await notifier.openLibraryItem(item, password: password);
      } else if (picked != null) {
        await notifier.openPickedPdf(picked, password: password);
      } else if (!kIsWeb && path != null && await File(path).exists()) {
        await notifier.openFile(path, password: password);
      } else if (bytes != null) {
        await notifier.openBytes(
          bytes,
          name: displayName,
          password: password,
        );
      } else {
        await notifier.openSample();
      }
      if (switchToViewerTab) {
        ref.read(shellNavProvider.notifier).select(2);
        if (context.mounted) {
          final nav = Navigator.of(context);
          if (nav.canPop()) nav.popUntil((route) => route.isFirst);
        }
      }
      return true;
    } catch (e) {
      if (!DocumentNotifier.isPasswordError(e)) {
        if (context.mounted) {
          showToolSnack(context, 'Unable to open "$displayName": $e', isError: true);
        }
        return false;
      }
      if (!context.mounted) return false;
      if (password != null) {
        showToolSnack(
          context,
          'Incorrect password for "$displayName". Please try again.',
          isError: true,
        );
      }
      final entered = await PasswordPromptDialog.show(context, displayName);
      if (entered == null) {
        // User cancelled password prompt; clear stale error state.
        return false;
      }
      password = entered;
    }
  }
  return false;
}

/// Checks if raw PDF bytes indicate encryption, for immediate validation.
bool isPdfEncryptedQuick(Uint8List bytes) =>
    PdfSecurityService.inspectPermissions(bytes).encrypted;

/// Saves tool output through the native save dialog, records it in the
/// activity history and shows a snack bar with quick actions.
Future<String?> saveToolOutput({
  required WidgetRef ref,
  required BuildContext context,
  required Uint8List bytes,
  required String fileName,
  required String extension,
  required String mimeType,
  required String operation,
  String? title,
  String? detail,
  String? dialogTitle,
}) async {
  final path = await FileService.saveExportFile(
    fileName: fileName,
    bytes: bytes,
    extension: extension,
    mimeType: mimeType,
    dialogTitle: dialogTitle ?? 'Save $operation Output',
  );
  if (path == null) return null;

  await ActivityLogService.add(
    operation: operation,
    title: title ?? fileName,
    detail: detail,
    outputPath: path,
  );

  if (context.mounted) {
    showToolSnack(
      context,
      '$operation complete · saved to ${FileService.getFileName(path)}',
      action: SnackBarAction(
        label: extension == 'pdf' ? 'Open' : 'Show',
        onPressed: () {
          if (extension == 'pdf') {
            openPdfInViewer(
              context,
              ref,
              path: kIsWeb ? null : path,
              bytes: bytes,
              name: fileName,
            );
          } else {
            FileService.openFileOrFolder(path);
          }
        },
      ),
    );
  }
  return path;
}

/// Standard scaffold used by every tool screen: app bar, gradient header and
/// a centred, scrollable content column.
class ToolScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? accent;
  final List<Widget> children;
  final List<Widget>? actions;

  const ToolScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.accent,
    required this.children,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = accent ?? theme.colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: actions,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ToolHeader(
                  title: title,
                  subtitle: subtitle,
                  icon: icon ?? Icons.picture_as_pdf_outlined,
                  accent: color,
                ),
                const SizedBox(height: 18),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;

  const _ToolHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: isDark ? 0.28 : 0.14),
            theme.cardColor,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accent, Color.lerp(accent, Colors.black, 0.25)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Elevated card section used for grouping tool controls.
class ToolSectionCard extends StatelessWidget {
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ToolSectionCard({
    super.key,
    this.title,
    this.icon,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.22 : 0.04,
            ),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    title!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

/// A file-selection summary card with icon, file name, meta and pick button.
class ToolFilePickerCard extends StatelessWidget {
  final String? fileName;
  final String? meta;
  final String placeholder;
  final String buttonLabel;
  final VoidCallback? onPick;
  final IconData icon;
  final Color? accent;
  final bool enabled;

  const ToolFilePickerCard({
    super.key,
    required this.fileName,
    this.meta,
    this.placeholder = 'Choose a PDF file to get started',
    required this.buttonLabel,
    required this.onPick,
    this.icon = Icons.picture_as_pdf_outlined,
    this.accent,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = accent ?? theme.colorScheme.primary;
    final hasFile = fileName != null && fileName!.isNotEmpty;
    return ToolSectionCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasFile ? fileName! : 'No PDF selected',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasFile ? (meta ?? 'Ready to process') : placeholder,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: enabled ? onPick : null,
            icon: const Icon(Icons.folder_open, size: 18),
            label: Text(hasFile ? 'Change' : buttonLabel),
          ),
        ],
      ),
    );
  }
}

/// Soft informational banner.
class ToolInfoBanner extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  final Widget? action;

  const ToolInfoBanner({
    super.key,
    required this.text,
    this.icon = Icons.info_outline,
    this.color,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: c),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Primary action button with busy indicator.
class ToolPrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;
  final Color? color;

  const ToolPrimaryButton({
    super.key,
    required this.label,
    this.icon = Icons.play_arrow_rounded,
    required this.onPressed,
    this.busy = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        backgroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: busy ? null : onPressed,
      icon: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            )
          : Icon(icon),
      label: Text(
        busy ? 'Processing…' : label,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Labelled slider with a value read-out.
class ToolSliderField extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String valueLabel;
  final ValueChanged<double>? onChanged;

  const ToolSliderField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.valueLabel,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                valueLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// Compact stat tile used on dashboards/analytics.
class ToolStatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const ToolStatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared empty-state placeholder.
class ToolEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  const ToolEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}
