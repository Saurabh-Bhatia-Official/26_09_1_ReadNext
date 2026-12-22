import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../state/settings_provider.dart';
import '../widgets/tools/tool_common.dart';

/// Module 49: Advanced Customization — themes, accent colours and text scaling.
class CustomizationScreen extends ConsumerStatefulWidget {
  const CustomizationScreen({super.key});

  @override
  ConsumerState<CustomizationScreen> createState() =>
      _CustomizationScreenState();
}

class _CustomizationScreenState extends ConsumerState<CustomizationScreen> {
  Future<void> _reset() async {
    final notifier = ref.read(settingsProvider.notifier);
    await notifier.setTheme(AppThemeMode.corporate);
    await notifier.setAccent(AppAccent.cobalt);
    await notifier.setTextScale(1.0);
    if (mounted) showToolSnack(context, 'Appearance reset to defaults.');
  }

  String _themeLabel(AppThemeMode mode) => switch (mode) {
    AppThemeMode.corporate => 'Corporate',
    AppThemeMode.dark => 'Midnight Dark',
    AppThemeMode.light => 'Daylight',
    AppThemeMode.sepia => 'Sepia Reading',
    AppThemeMode.system => 'Follow System',
  };

  IconData _themeIcon(AppThemeMode mode) => switch (mode) {
    AppThemeMode.corporate => Icons.business_center_outlined,
    AppThemeMode.dark => Icons.dark_mode_outlined,
    AppThemeMode.light => Icons.light_mode_outlined,
    AppThemeMode.sepia => Icons.menu_book_outlined,
    AppThemeMode.system => Icons.brightness_auto_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);

    return ToolScaffold(
      title: 'Advanced Customization',
      subtitle:
          'Fine-tune your workspace: theme mode, accent colour and reading text scale — changes apply live across the whole app.',
      icon: Icons.tune_rounded,
      accent: const Color(0xFF0D9488),
      actions: [
        TextButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: const Text('Reset'),
        ),
      ],
      children: [
        ToolSectionCard(
          title: 'Live preview',
          icon: Icons.visibility_outlined,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [
                  settings.accent.color.withValues(alpha: 0.22),
                  theme.cardColor,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: settings.accent.color.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: settings.accent.color,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(settings.accent.icon, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ReadNext · ${_themeLabel(settings.themeMode)} · ${settings.accent.label}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'The quick brown fox jumps over the lazy dog. 0123456789',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.72,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ToolSectionCard(
          title: 'Theme mode',
          icon: Icons.palette_outlined,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in AppThemeMode.values)
                ChoiceChip(
                  avatar: Icon(_themeIcon(mode), size: 16),
                  label: Text(_themeLabel(mode)),
                  selected: settings.themeMode == mode,
                  onSelected: (_) => notifier.setTheme(mode),
                ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Accent colour',
          icon: Icons.color_lens_outlined,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final accent in AppAccent.values)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => notifier.setAccent(accent),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: accent.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: settings.accent == accent
                            ? accent.color
                            : theme.dividerColor.withValues(alpha: 0.6),
                        width: settings.accent == accent ? 2.2 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: accent.color,
                            shape: BoxShape.circle,
                          ),
                          child: settings.accent == accent
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 12,
                                )
                              : null,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          accent.label,
                          style: TextStyle(
                            fontWeight: settings.accent == accent
                                ? FontWeight.w800
                                : FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Reading text size',
          icon: Icons.format_size_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ToolSliderField(
                label: 'Text scale',
                value: settings.textScale,
                min: 0.85,
                max: 1.25,
                divisions: 8,
                valueLabel: '${(settings.textScale * 100).round()}%',
                onChanged: (v) => notifier.setTextScale(v),
              ),
              Text(
                'Scales text across the entire app — useful for high-DPI displays and comfortable reading. Current value: ${(settings.textScale * 100).round()}%.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Workspace layout',
          icon: Icons.view_sidebar_outlined,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Show the desktop navigation rail by default',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Toggle anytime with the menu button or Ctrl+B',
              style: TextStyle(fontSize: 11.5),
            ),
            value: settings.isLeftPanelOpen,
            onChanged: (_) => notifier.toggleLeftPanel(),
          ),
        ),
      ],
    );
  }
}
