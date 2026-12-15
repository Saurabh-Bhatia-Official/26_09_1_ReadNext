import 'package:material_ui/material_ui.dart';
import '../config/app_config.dart';

enum ScreenTier {
  smallMobile,
  standardMobile,
  largeMobile,
  tablet,
  smallDesktop,
  standardDesktop,
  largeDesktop,
}

class ResponsiveBreakpoints {
  ResponsiveBreakpoints._();

  static ScreenTier ofWidth(double width) {
    if (width < 380) return ScreenTier.smallMobile;
    if (width < 520) return ScreenTier.standardMobile;
    if (width < 720) return ScreenTier.largeMobile;
    if (width < 1024) return ScreenTier.tablet;
    if (width < 1280) return ScreenTier.smallDesktop;
    if (width < 1600) return ScreenTier.standardDesktop;
    return ScreenTier.largeDesktop;
  }

  static bool isMobile(double width) => width < 720;
  static bool isTablet(double width) => width >= 720 && width < 1024;
  static bool isDesktop(double width) => width >= 1024;

  static int gridColumns(double width, {int minItemWidth = 260}) {
    final usable = width.clamp(280, AppConfig.maxContentWidth);
    return (usable / minItemWidth).floor().clamp(1, 5);
  }
}

class MaxWidthContainer extends StatelessWidget {
  const MaxWidthContainer({
    super.key,
    required this.child,
    this.maxWidth = AppConfig.maxContentWidth,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: padding != null ? Padding(padding: padding!, child: child) : child,
      ),
    );
  }
}

class ProBadge extends StatelessWidget {
  const ProBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 2 : 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D4ED8), Color(0xFF7C3AED)],
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'PRO',
        style: TextStyle(
          color: Colors.white,
          fontSize: compact ? 9.5 : 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 32, color: cs.primary),
                ),
                const SizedBox(height: 14),
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant), textAlign: TextAlign.center),
                if (action != null) ...[
                  const SizedBox(height: 16),
                  action!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProUpgradePrompt extends StatelessWidget {
  const ProUpgradePrompt({
    super.key,
    required this.moduleTitle,
    required this.description,
    required this.onUpgradePressed,
  });

  final String moduleTitle;
  final String description;
  final VoidCallback onUpgradePressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ProBadge(),
                const SizedBox(height: 12),
                Text(moduleTitle, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: onUpgradePressed,
                  icon: const Icon(Icons.workspace_premium_rounded),
                  label: const Text('Upgrade to ReadNext Pro (Test Flow)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
