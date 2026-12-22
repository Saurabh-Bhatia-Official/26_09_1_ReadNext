import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/app_models.dart';
import '../../../state/auth_provider.dart';
import '../../../state/backend_providers.dart';
import '../../../state/library_provider.dart';
import '../../../state/license_provider.dart';
import '../../../state/settings_provider.dart';
import '../widgets/common/motion.dart';
import '../widgets/tools/tool_common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FadeSlideIn(child: _buildHeader(theme)),
                const SizedBox(height: 24),

                // Appearance & Theme
                FadeSlideIn(
                  delay: const Duration(milliseconds: 60),
                  child: _SectionTitle(
                    icon: Icons.palette_outlined,
                    title: 'Appearance & Theme',
                    subtitle: 'Pick a look that fits your reading environment',
                  ),
                ),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 90),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 620;
                      final width = isWide
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: AppThemeMode.values.map((mode) {
                          final selected = settings.themeMode == mode;
                          return SizedBox(
                            width: width,
                            child: _ThemeOptionCard(
                              mode: mode,
                              accent: settings.accent,
                              selected: selected,
                              onTap: () => notifier.setTheme(mode),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 28),

                // Accent Colour
                FadeSlideIn(
                  delay: const Duration(milliseconds: 120),
                  child: _SectionTitle(
                    icon: Icons.color_lens_outlined,
                    title: 'Accent Colour',
                    subtitle:
                        'Recolours buttons, highlights, sliders and selection states live',
                  ),
                ),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 150),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: AppAccent.values.map((accent) {
                            final selected = settings.accent == accent;
                            return _AccentSwatch(
                              accent: accent,
                              selected: selected,
                              onTap: () => notifier.setAccent(accent),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Icon(
                              settings.accent.icon,
                              size: 16,
                              color: settings.accent.color,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${settings.accent.label} accent selected',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // Display & Accessibility
                FadeSlideIn(
                  delay: const Duration(milliseconds: 180),
                  child: _SectionTitle(
                    icon: Icons.text_fields_rounded,
                    title: 'Display & Accessibility',
                    subtitle: 'Scale interface text for comfortable reading',
                  ),
                ),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 210),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.format_size,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Text size',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${(settings.textScale * 100).round()}%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              'A',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Expanded(
                              child: Slider(
                                value: settings.textScale,
                                min: 0.85,
                                max: 1.25,
                                divisions: 8,
                                label: '${(settings.textScale * 100).round()}%',
                                onChanged: (val) => notifier.setTextScale(val),
                              ),
                            ),
                            Text(
                              'A',
                              style: TextStyle(
                                fontSize: 20,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.dividerColor),
                          ),
                          child: Text(
                            'Preview — Read. Manage. Move Forward.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Drag to resize text across the whole workspace.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.restart_alt, size: 16),
                              label: const Text('Reset'),
                              onPressed: () => notifier.setTextScale(1.0),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // Subscription & Dummy Payment (Module 49)
                FadeSlideIn(
                  delay: const Duration(milliseconds: 225),
                  child: _SectionTitle(
                    icon: Icons.workspace_premium_outlined,
                    title: 'Subscription & Plan (Dummy Test Payment)',
                    subtitle:
                        'Switch between Free (35 modules) and Pro (all 50 modules) with simulated payment',
                  ),
                ),
                const SizedBox(height: 12),
                const _SubscriptionAndSyncSection(),

                const SizedBox(height: 28),

                // Reading Goals & Reminders (Module 44)
                FadeSlideIn(
                  delay: const Duration(milliseconds: 235),
                  child: _SectionTitle(
                    icon: Icons.flag_outlined,
                    title: 'Reading Goals & Reminders',
                    subtitle: 'Set daily page targets and reminder schedule',
                  ),
                ),
                const SizedBox(height: 12),
                const _ReadingGoalsSection(),

                const SizedBox(height: 28),

                // Data Management & Diagnostics (Module 50 & 34)
                FadeSlideIn(
                  delay: const Duration(milliseconds: 237),
                  child: _SectionTitle(
                    icon: Icons.lock_outline_rounded,
                    title: 'Security & App Lock PIN',
                    subtitle: 'Protect your offline workspace with a local PIN',
                  ),
                ),
                const SizedBox(height: 12),
                const _AppLockSection(),

                const SizedBox(height: 28),

                // Data Management & Diagnostics (Module 50)
                FadeSlideIn(
                  delay: const Duration(milliseconds: 238),
                  child: _SectionTitle(
                    icon: Icons.health_and_safety_outlined,
                    title: 'Data Management & Diagnostics',
                    subtitle:
                        'Manage local SQLite storage, 30-day trash cleanup, history and diagnostics',
                  ),
                ),
                const SizedBox(height: 12),
                const _DiagnosticsSection(),

                const SizedBox(height: 28),

                // Privacy & Offline Architecture
                FadeSlideIn(
                  delay: const Duration(milliseconds: 240),
                  child: _SectionTitle(
                    icon: Icons.verified_user_outlined,
                    title: 'Privacy & Offline Processing',
                  ),
                ),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 270),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF10B981).withValues(alpha: 0.12),
                          theme.cardColor,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF10B981,
                            ).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.shield_outlined,
                            color: Color(0xFF10B981),
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '100% Offline-First Architecture',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'All PDF operations, compression, OCR, conversion, and editing run strictly on your local device. Documents are never uploaded to any cloud server.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.7,
                                  ),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // About ReadNext
                FadeSlideIn(
                  delay: const Duration(milliseconds: 300),
                  child: _SectionTitle(
                    icon: Icons.info_outline,
                    title: 'About ReadNext',
                  ),
                ),
                const SizedBox(height: 12),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 330),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                theme.colorScheme.primary,
                                const Color(0xFF06B6D4),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              AppConstants.appLogoIcon,
                              width: 50,
                              height: 50,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppConstants.appName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${AppConstants.appTagline} • Local & Offline Processing',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Developed by ${AppConstants.developerName} • Platform: Windows (Desktop Native)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'v${AppConstants.appVersion}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [theme.colorScheme.primary, const Color(0xFF06B6D4)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(Icons.tune_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Settings & Personalisation',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Make ReadNext feel like yours — themes, colours and text size.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const _SectionTitle({required this.icon, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeOptionCard extends StatefulWidget {
  final AppThemeMode mode;
  final AppAccent accent;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionCard({
    required this.mode,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_ThemeOptionCard> createState() => _ThemeOptionCardState();
}

class _ThemeOptionCardState extends State<_ThemeOptionCard> {
  bool _hovered = false;

  String get _title {
    switch (widget.mode) {
      case AppThemeMode.corporate:
        return 'Corporate Executive';
      case AppThemeMode.light:
        return 'Light';
      case AppThemeMode.dark:
        return 'Dark';
      case AppThemeMode.sepia:
        return 'Sepia / Eye-Care';
      case AppThemeMode.system:
        return 'Match System';
    }
  }

  String get _subtitle {
    switch (widget.mode) {
      case AppThemeMode.corporate:
        return 'High-end navy & slate for enterprise productivity';
      case AppThemeMode.light:
        return 'Clean high-contrast for daytime reading';
      case AppThemeMode.dark:
        return 'Sleek low-light theme that reduces strain';
      case AppThemeMode.sepia:
        return 'Warm paper tone for long reading sessions';
      case AppThemeMode.system:
        return 'Follows your device light / dark setting';
    }
  }

  IconData get _icon {
    switch (widget.mode) {
      case AppThemeMode.corporate:
        return Icons.business_center_outlined;
      case AppThemeMode.light:
        return Icons.light_mode_outlined;
      case AppThemeMode.dark:
        return Icons.dark_mode_outlined;
      case AppThemeMode.sepia:
        return Icons.menu_book_outlined;
      case AppThemeMode.system:
        return Icons.brightness_auto_outlined;
    }
  }

  List<Color> get _previewColors {
    final accent = widget.accent.color;
    switch (widget.mode) {
      case AppThemeMode.corporate:
        return [
          const Color(0xFF0B1220),
          Color.lerp(const Color(0xFF1E3A8A), accent, 0.5)!,
          accent,
        ];
      case AppThemeMode.light:
        return [
          const Color(0xFFF8FAFC),
          Color.lerp(Colors.white, accent, 0.4)!,
          accent,
        ];
      case AppThemeMode.dark:
        return [
          const Color(0xFF0B1120),
          const Color(0xFF1E293B),
          Color.lerp(const Color(0xFF334155), accent, 0.7)!,
        ];
      case AppThemeMode.sepia:
        return [
          const Color(0xFFF5EBE1),
          const Color(0xFFE7D6C2),
          const Color(0xFF8B5E3C),
        ];
      case AppThemeMode.system:
        return [
          const Color(0xFF0F172A),
          const Color(0xFF64748B),
          const Color(0xFFF8FAFC),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.selected;
    final borderColor = s
        ? theme.colorScheme.primary
        : (_hovered
              ? theme.colorScheme.primary.withValues(alpha: 0.5)
              : theme.dividerColor);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _hovered && !s ? -2 : 0, 0),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: s
                ? theme.colorScheme.primary.withValues(alpha: 0.08)
                : theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: s ? 1.8 : 1),
            boxShadow: [
              if (s)
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.2),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                )
              else if (_hovered)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Row(
            children: [
              // Mini theme preview
              Container(
                width: 62,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _previewColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: widget.accent.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 20,
                            height: 4,
                            decoration: BoxDecoration(
                              color:
                                  (theme.brightness == Brightness.dark &&
                                      widget.mode != AppThemeMode.sepia &&
                                      widget.mode != AppThemeMode.light)
                                  ? Colors.white.withValues(alpha: 0.65)
                                  : const Color(
                                      0xFF1E293B,
                                    ).withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            width: 14,
                            height: 5,
                            decoration: BoxDecoration(
                              color: widget.accent.color.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 8,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _icon,
                          size: 15,
                          color: s
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: s
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.62,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: s ? theme.colorScheme.primary : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: s ? theme.colorScheme.primary : theme.dividerColor,
                    width: 1.6,
                  ),
                ),
                child: s
                    ? Icon(
                        Icons.check,
                        size: 15,
                        color: theme.colorScheme.onPrimary,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccentSwatch extends StatefulWidget {
  final AppAccent accent;
  final bool selected;
  final VoidCallback onTap;

  const _AccentSwatch({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_AccentSwatch> createState() => _AccentSwatchState();
}

class _AccentSwatchState extends State<_AccentSwatch> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.accent.color;
    final selected = widget.selected;

    return Tooltip(
      message: widget.accent.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 190),
                curve: Curves.easeOutCubic,
                width: selected ? 52 : 44,
                height: selected ? 52 : 44,
                transform: Matrix4.translationValues(
                  0,
                  _hovered && !selected ? -2 : 0,
                  0,
                ),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? color : Colors.transparent,
                    width: 2.5,
                  ),
                  boxShadow: [
                    if (selected || _hovered)
                      BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color.lerp(color, Colors.white, 0.3)!, color],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check, color: Colors.white, size: 20)
                      : null,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.accent.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubscriptionAndSyncSection extends ConsumerStatefulWidget {
  const _SubscriptionAndSyncSection();

  @override
  ConsumerState<_SubscriptionAndSyncSection> createState() =>
      _SubscriptionAndSyncSectionState();
}

class _SubscriptionAndSyncSectionState
    extends ConsumerState<_SubscriptionAndSyncSection> {
  String _paymentMethod = 'TEST_VISA_4242';
  LicensePlan _selectedPlan = LicensePlan.annual;
  bool _simulateFailure = false;
  bool _busy = false;
  List<SubscriptionHistoryModel> _history = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadHistory);
  }

  Future<void> _loadHistory() async {
    final uid = ref.read(activeUserIdProvider);
    if (uid == null) return;
    try {
      final list = await ref
          .read(libraryRepoProvider)
          .listSubscriptionHistory(uid);
      if (mounted) setState(() => _history = list);
    } catch (_) {}
  }

  Future<void> _runDummyPayment() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(licenseProvider.notifier)
          .upgradeWithDummyPayment(
            paymentMethod: _paymentMethod,
            simulateFailure: _simulateFailure,
            plan: _selectedPlan,
          );
      await _loadHistory();
      if (mounted) {
        showToolSnack(
          context,
          'Dummy payment succeeded! ReadNext ${_selectedPlan.name.toUpperCase()} Pro is active.',
        );
      }
    } catch (e) {
      await _loadHistory();
      if (mounted) {
        showToolSnack(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downgrade() async {
    setState(() => _busy = true);
    try {
      await ref.read(licenseProvider.notifier).downgradeToFreePlan();
      await _loadHistory();
      if (mounted) {
        showToolSnack(
          context,
          'Switched to Free plan. All your documents, folders, bookmarks & notes are preserved.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final license = ref.watch(licenseProvider);
    final auth = ref.watch(authProvider);
    final syncSvc = ref.watch(syncServiceProvider);

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Active Plan: ${license.isPremium ? license.planLabel : 'Free (35 Modules)'}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Account: ${auth.user?.displayName ?? 'Guest'} (${auth.user?.isDemo == true ? 'Offline Demo' : 'Standard'})',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (license.isPremium
                              ? const Color(0xFFF59E0B)
                              : theme.colorScheme.primary)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      license.isPremium ? 'PRO ACTIVE' : 'FREE TIER',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: license.isPremium
                            ? const Color(0xFFD97706)
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final plan in [
                    LicensePlan.monthly,
                    LicensePlan.annual,
                    LicensePlan.lifetime,
                  ])
                    ChoiceChip(
                      label: Text(switch (plan) {
                        LicensePlan.monthly => 'Monthly (₹149)',
                        LicensePlan.annual => 'Annual (₹999)',
                        LicensePlan.lifetime => 'Lifetime (₹2,499)',
                        LicensePlan.none => 'Free',
                      }),
                      selected: _selectedPlan == plan,
                      onSelected: (_) => setState(() => _selectedPlan = plan),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _paymentMethod,
                      items: const [
                        DropdownMenuItem(
                          value: 'TEST_VISA_4242',
                          child: Text(
                            'Test Visa •••• 4242',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'TEST_UPI_SUCCESS',
                          child: Text(
                            'Test UPI (Success)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'TEST_CARD_FAIL',
                          child: Text(
                            'Test Declined Card',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _paymentMethod = v);
                      },
                    ),
                  ),
                  FilterChip(
                    label: const Text('Simulate Payment Failure'),
                    selected: _simulateFailure,
                    onSelected: (v) => setState(() => _simulateFailure = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _runDummyPayment,
                    icon: const Icon(Icons.credit_score_outlined, size: 18),
                    label: Text(
                      license.isPremium
                          ? 'Switch / Renew Pro (Test Pay)'
                          : 'Upgrade to Pro (Test Pay)',
                    ),
                  ),
                  if (license.isPremium)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _downgrade,
                      icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                      label: const Text('Switch to Free'),
                    ),
                ],
              ),
              if (_history.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 6),
                Text(
                  'Recent Subscription Events (${_history.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                for (final h in _history.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${h.fromPlan} → ${h.toPlan} · ${h.status}${h.paymentRef != null ? ' (${h.paymentRef})' : ''}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // SQLite / PostgreSQL Sync Panel (Modules 47 & 48)
        ListenableBuilder(
          listenable: syncSvc,
          builder: (context, _) {
            final s = syncSvc.status;
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        s.isOnline
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        color: s.isOnline
                            ? const Color(0xFF10B981)
                            : const Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.isOnline
                                  ? 'Online · SQLite ↔ PostgreSQL Sync Ready'
                                  : 'Offline Mode · Local SQLite Active',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'Pending outbox: ${s.pendingCount} · Files synced: ${s.fileSyncedCount} · Conflicts: ${s.conflictCount}',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.65,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: s.isSyncing ? null : () => syncSvc.syncNow(),
                        icon: s.isSyncing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.sync_rounded, size: 18),
                        label: Text(s.isSyncing ? 'Syncing…' : 'Sync Now'),
                      ),
                    ],
                  ),
                  if (s.lastError != null && s.lastError!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      s.lastError!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.72,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ReadingGoalsSection extends ConsumerStatefulWidget {
  const _ReadingGoalsSection();

  @override
  ConsumerState<_ReadingGoalsSection> createState() =>
      _ReadingGoalsSectionState();
}

class _ReadingGoalsSectionState extends ConsumerState<_ReadingGoalsSection> {
  final _pagesCtrl = TextEditingController();
  final _minsCtrl = TextEditingController();
  bool _reminderEnabled = false;
  int _hour = 20;
  int _minute = 0;
  bool _initialized = false;

  @override
  void dispose() {
    _pagesCtrl.dispose();
    _minsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activity = ref.watch(settingsProvider).readingActivity;
    final goal = activity.goal;
    if (!_initialized) {
      _pagesCtrl.text = '${goal.dailyPagesTarget}';
      _minsCtrl.text = '${goal.dailyMinutesTarget}';
      _reminderEnabled = goal.reminderEnabled;
      _hour = goal.reminderHour;
      _minute = goal.reminderMinute;
      _initialized = true;
    }

    return Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _pagesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily pages target',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _minsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily minutes target',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Daily reading reminder'),
            subtitle: Text(
              'Today: ${activity.todayPages} pages · Reminder at ${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}',
            ),
            value: _reminderEnabled,
            onChanged: (v) => setState(() => _reminderEnabled = v),
          ),
          Wrap(
            spacing: 10,
            children: [
              if (_reminderEnabled)
                OutlinedButton.icon(
                  icon: const Icon(Icons.access_time, size: 17),
                  label: const Text('Change Time'),
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: _hour, minute: _minute),
                    );
                    if (picked != null) {
                      setState(() {
                        _hour = picked.hour;
                        _minute = picked.minute;
                      });
                    }
                  },
                ),
              FilledButton.icon(
                icon: const Icon(Icons.save_outlined, size: 17),
                label: const Text('Save Goal'),
                onPressed: () async {
                  await ref.read(settingsProvider.notifier).saveReadingGoal(
                        goal.copyWith(
                          dailyPagesTarget:
                              int.tryParse(_pagesCtrl.text.trim()) ?? 20,
                          dailyMinutesTarget:
                              int.tryParse(_minsCtrl.text.trim()) ?? 30,
                          reminderEnabled: _reminderEnabled,
                          reminderHour: _hour,
                          reminderMinute: _minute,
                        ),
                      );
                  if (context.mounted) {
                    showToolSnack(context, 'Reading goal & reminder saved.');
                  }
                },
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}

class _DiagnosticsSection extends ConsumerStatefulWidget {
  const _DiagnosticsSection();

  @override
  ConsumerState<_DiagnosticsSection> createState() =>
      _DiagnosticsSectionState();
}

class _AppLockSection extends ConsumerStatefulWidget {
  const _AppLockSection();

  @override
  ConsumerState<_AppLockSection> createState() => _AppLockSectionState();
}

class _AppLockSectionState extends ConsumerState<_AppLockSection> {
  final _pinCtrl = TextEditingController();

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  settings.appLockEnabled
                      ? Icons.lock_rounded
                      : Icons.lock_open_rounded,
                  color: settings.appLockEnabled
                      ? const Color(0xFF10B981)
                      : theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    settings.appLockEnabled
                        ? 'App Lock PIN is enabled'
                        : 'App Lock PIN is disabled',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (settings.appLockEnabled)
                  OutlinedButton.icon(
                    onPressed: () => notifier.lockApp(),
                    icon: const Icon(Icons.lock_clock_outlined, size: 16),
                    label: const Text('Lock Now'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Set 4+ digit PIN',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: () async {
                    final pin = _pinCtrl.text.trim();
                    if (pin.length < 4) {
                      showToolSnack(
                        context,
                        'Enter a PIN of at least 4 digits.',
                        isError: true,
                      );
                      return;
                    }
                    await notifier.configureAppLock(enabled: true, pin: pin);
                    _pinCtrl.clear();
                    if (context.mounted) {
                      showToolSnack(context, 'App Lock PIN enabled.');
                    }
                  },
                  icon: const Icon(Icons.shield_outlined, size: 17),
                  label: Text(settings.appLockEnabled ? 'Update PIN' : 'Enable PIN'),
                ),
              ],
            ),
            if (settings.appLockEnabled) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () async {
                  await notifier.configureAppLock(enabled: false);
                  if (context.mounted) {
                    showToolSnack(context, 'App Lock PIN disabled.');
                  }
                },
                icon: const Icon(Icons.lock_reset_outlined, size: 17),
                label: const Text('Disable App Lock'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiagnosticsSectionState extends ConsumerState<_DiagnosticsSection> {
  String? _diagReport;
  bool _running = false;

  Future<void> _runDiagnostics() async {
    setState(() => _running = true);
    final apiHealthy = await ref.read(apiClientProvider).checkHealth();
    final lib = ref.read(libraryProvider);
    final sync = ref.read(syncServiceProvider).status;
    if (!mounted) return;
    setState(() {
      _running = false;
      _diagReport =
          'Backend API: ${apiHealthy ? 'Reachable' : 'Offline (SQLite active)'} • '
          'Documents: ${lib.activeItems.length} • Folders: ${lib.folders.length} • '
          'Trash: ${lib.trashedItems.length} • Pending Sync: ${sync.pendingCount}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: _running ? null : _runDiagnostics,
                icon: const Icon(Icons.fact_check_outlined, size: 17),
                label: Text(_running ? 'Checking…' : 'Run Diagnostics'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final count = await ref
                      .read(libraryProvider.notifier)
                      .purgeExpiredTrash();
                  if (context.mounted) {
                    showToolSnack(
                      context,
                      'Trash cleanup complete: $count expired item(s) purged.',
                    );
                  }
                },
                icon: const Icon(Icons.auto_delete_outlined, size: 17),
                label: const Text('Clean 30d Trash'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref
                      .read(settingsProvider.notifier)
                      .clearRecentDocuments();
                  await ref
                      .read(libraryProvider.notifier)
                      .clearReadingHistory();
                  if (context.mounted) {
                    showToolSnack(context, 'Reading history cleared.');
                  }
                },
                icon: const Icon(Icons.history_toggle_off, size: 17),
                label: const Text('Clear Reading History'),
              ),
            ],
          ),
          if (_diagReport != null) ...[
            const SizedBox(height: 12),
            Text(
              _diagReport!,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}
