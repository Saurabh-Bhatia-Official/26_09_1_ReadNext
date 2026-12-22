import 'package:material_ui/material_ui.dart';

enum AppThemeMode { corporate, dark, light, sepia, system }

/// Accent colours the user can pick from to personalise the entire palette.
enum AppAccent {
  cobalt(Color(0xFF2563EB), 'Cobalt', Icons.water_drop_outlined),
  violet(Color(0xFF7C3AED), 'Violet', Icons.auto_awesome_outlined),
  emerald(Color(0xFF10B981), 'Emerald', Icons.eco_outlined),
  amber(Color(0xFFF59E0B), 'Amber', Icons.wb_sunny_outlined),
  rose(Color(0xFFF43F5E), 'Rose', Icons.local_florist_outlined),
  cyan(Color(0xFF06B6D4), 'Cyan', Icons.bubble_chart_outlined);

  final Color color;
  final String label;
  final IconData icon;

  const AppAccent(this.color, this.label, this.icon);
}

/// Soft page transition used for all pushed routes: a gentle fade combined
/// with a small upward slide so navigation never feels abrupt.
class SoftPageTransitionsBuilder extends PageTransitionsBuilder {
  const SoftPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class AppTheme {
  static const _transitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: SoftPageTransitionsBuilder(),
      TargetPlatform.iOS: SoftPageTransitionsBuilder(),
      TargetPlatform.linux: SoftPageTransitionsBuilder(),
      TargetPlatform.macOS: SoftPageTransitionsBuilder(),
      TargetPlatform.windows: SoftPageTransitionsBuilder(),
    },
  );

  /// Returns the theme for [mode], tinted with [accent].
  static ThemeData themeFor(
    AppThemeMode mode, {
    AppAccent accent = AppAccent.cobalt,
  }) {
    switch (mode) {
      case AppThemeMode.corporate:
        return _corporate(accent);
      case AppThemeMode.dark:
        return _dark(accent);
      case AppThemeMode.light:
        return _light(accent);
      case AppThemeMode.sepia:
        return _sepia(accent);
      case AppThemeMode.system:
        return _corporate(accent);
    }
  }

  // Corporate Executive Theme (Default)
  static ThemeData get corporateTheme => _corporate(AppAccent.cobalt);

  // Light Theme
  static ThemeData get lightTheme => _light(AppAccent.cobalt);

  // Dark Theme
  static ThemeData get darkTheme => _dark(AppAccent.cobalt);

  // Sepia / Eye-Care Theme
  static ThemeData get sepiaTheme => _sepia(AppAccent.cobalt);

  static Color _onColor(Color color) =>
      color.computeLuminance() > 0.42 ? const Color(0xFF0B1220) : Colors.white;

  static ThemeData _corporate(AppAccent accent) {
    const surfaceColor = Color(0xFF0F172A);
    const canvasBg = Color(0xFF090E17);
    const cardBg = Color(0xFF131F37);
    const borderColor = Color(0xFF1E2E4A);
    final primary = accent.color;
    final onPrimary = _onColor(primary);
    final primaryContainer = Color.lerp(
      accent.color,
      const Color(0xFF0F172A),
      0.62,
    )!;
    final onPrimaryContainer = Color.lerp(accent.color, Colors.white, 0.72)!;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: primaryContainer,
          onPrimaryContainer: onPrimaryContainer,
          secondary: const Color(0xFF38BDF8),
          onSecondary: const Color(0xFF082032),
          secondaryContainer: const Color(0xFF143A52),
          onSecondaryContainer: const Color(0xFFBAE6FD),
          tertiary: const Color(0xFFA78BFA),
          error: const Color(0xFFF87171),
          onError: const Color(0xFF2A0606),
          surface: surfaceColor,
          onSurface: const Color(0xFFF1F5F9),
          onSurfaceVariant: const Color(0xFF94A3B8),
          surfaceContainerLowest: const Color(0xFF060A12),
          surfaceContainerLow: const Color(0xFF0B1322),
          surfaceContainer: cardBg,
          surfaceContainerHigh: const Color(0xFF192845),
          surfaceContainerHighest: const Color(0xFF1F3255),
          outline: const Color(0xFF334563),
          outlineVariant: const Color(0xFF1B2A44),
          inverseSurface: const Color(0xFFE2E8F0),
          onInverseSurface: const Color(0xFF0F172A),
        );

    return _base(
      scheme: scheme,
      scaffoldBg: canvasBg,
      appBarBg: const Color(0xFF0E1626),
      cardBg: cardBg,
      divider: borderColor,
      pageTransitions: _transitions,
      navRail: true,
    );
  }

  static ThemeData _light(AppAccent accent) {
    final primary = Color.lerp(accent.color, Colors.black, 0.16)!;
    final onPrimary = _onColor(primary);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent.color,
          brightness: Brightness.light,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: Color.lerp(accent.color, Colors.white, 0.78)!,
          onPrimaryContainer: Color.lerp(accent.color, Colors.black, 0.55)!,
          secondary: const Color(0xFF0284C7),
          surface: const Color(0xFFF8FAFC),
          onSurface: const Color(0xFF0F172A),
          onSurfaceVariant: const Color(0xFF526075),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF6F8FB),
          surfaceContainer: Colors.white,
          surfaceContainerHigh: const Color(0xFFEEF2F7),
          surfaceContainerHighest: const Color(0xFFE2E8F0),
          outline: const Color(0xFFCBD5E1),
          outlineVariant: const Color(0xFFE2E8F0),
        );

    return _base(
      scheme: scheme,
      scaffoldBg: const Color(0xFFEEF2F7),
      appBarBg: Colors.white,
      cardBg: Colors.white,
      divider: const Color(0xFFE2E8F0),
      pageTransitions: _transitions,
      navRail: false,
    );
  }

  static ThemeData _dark(AppAccent accent) {
    final primary = Color.lerp(accent.color, Colors.white, 0.2)!;
    final onPrimary = _onColor(primary);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent.color,
          brightness: Brightness.dark,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: Color.lerp(
            accent.color,
            const Color(0xFF0B1220),
            0.55,
          )!,
          onPrimaryContainer: Color.lerp(accent.color, Colors.white, 0.78)!,
          secondary: const Color(0xFF7DD3FC),
          surface: const Color(0xFF131C2E),
          onSurface: const Color(0xFFF1F5F9),
          onSurfaceVariant: const Color(0xFF94A3B8),
          surfaceContainerLowest: const Color(0xFF080C15),
          surfaceContainerLow: const Color(0xFF0E1626),
          surfaceContainer: const Color(0xFF131C2E),
          surfaceContainerHigh: const Color(0xFF1B273D),
          surfaceContainerHighest: const Color(0xFF25344E),
          outline: const Color(0xFF3A4A66),
          outlineVariant: const Color(0xFF223049),
        );

    return _base(
      scheme: scheme,
      scaffoldBg: const Color(0xFF0B1120),
      appBarBg: const Color(0xFF101827),
      cardBg: const Color(0xFF131C2E),
      divider: const Color(0xFF223049),
      pageTransitions: _transitions,
      navRail: true,
    );
  }

  static ThemeData _sepia(AppAccent accent) {
    const paper = Color(0xFFF5EBE1);
    final accentTint = Color.lerp(accent.color, const Color(0xFF6B4423), 0.45)!;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent.color,
          brightness: Brightness.light,
        ).copyWith(
          primary: const Color(0xFF8B5E3C),
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFEADBC8),
          onPrimaryContainer: const Color(0xFF4A2F1B),
          secondary: accentTint,
          onSecondary: Colors.white,
          surface: paper,
          onSurface: const Color(0xFF38291F),
          onSurfaceVariant: const Color(0xFF6B5646),
          surfaceContainerLowest: const Color(0xFFFBF5EE),
          surfaceContainerLow: const Color(0xFFF7EFE6),
          surfaceContainer: paper,
          surfaceContainerHigh: const Color(0xFFEFE2D3),
          surfaceContainerHighest: const Color(0xFFE7D6C2),
          outline: const Color(0xFFD2BBA0),
          outlineVariant: const Color(0xFFDCC8B3),
        );

    return _base(
      scheme: scheme,
      scaffoldBg: const Color(0xFFEADBCE),
      appBarBg: paper,
      cardBg: paper,
      divider: const Color(0xFFDCC8B3),
      pageTransitions: _transitions,
      navRail: false,
    );
  }

  static ThemeData _base({
    required ColorScheme scheme,
    required Color scaffoldBg,
    required Color appBarBg,
    required Color cardBg,
    required Color divider,
    required PageTransitionsTheme pageTransitions,
    required bool navRail,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      visualDensity: VisualDensity.standard,
      splashFactory: InkRipple.splashFactory,
    );

    final textTheme = base.textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.15,
          ),
          titleSmall: base.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.35),
          bodySmall: base.textTheme.bodySmall?.copyWith(height: 1.35),
        );

    return base.copyWith(
      textTheme: textTheme,
      pageTransitionsTheme: pageTransitions,
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        iconTheme: IconThemeData(
          color: scheme.onSurface.withValues(alpha: 0.85),
        ),
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.28),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: divider, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(color: divider, thickness: 1, space: 1),
      dividerColor: divider,
      iconTheme: IconThemeData(
        color: scheme.onSurface.withValues(alpha: 0.86),
        size: 20,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: appBarBg,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.22 : 0.14),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        selectedIconTheme: IconThemeData(color: scheme.primary, size: 22),
        unselectedIconTheme: IconThemeData(
          color: scheme.onSurfaceVariant,
          size: 22,
        ),
        selectedLabelTextStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.2,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: appBarBg,
        elevation: 0,
        height: 64,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.24 : 0.14),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style:
            ElevatedButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.pressed)
                    ? scheme.onPrimary.withValues(alpha: 0.12)
                    : null,
              ),
            ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.7)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurface.withValues(alpha: 0.86),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          highlightColor: scheme.primary.withValues(alpha: 0.12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
          fontSize: 13,
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.primary.withValues(
          alpha: isDark ? 0.22 : 0.16,
        ),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.14),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 7,
          elevation: 2,
          pressedElevation: 4,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
        valueIndicatorColor: scheme.primary,
        valueIndicatorTextStyle: TextStyle(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
        showValueIndicator: ShowValueIndicator.onDrag,
        tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 2),
        activeTickMarkColor: scheme.onPrimary.withValues(alpha: 0.55),
        inactiveTickMarkColor: scheme.onSurfaceVariant.withValues(alpha: 0.25),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return isDark ? const Color(0xFF94A3B8) : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.onSurfaceVariant.withValues(alpha: 0.28);
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(scheme.onPrimary),
        side: BorderSide(color: scheme.outline, width: 1.6),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.outline;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primary,
        disabledColor: scheme.surfaceContainerHigh,
        labelStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: TextStyle(
          color: scheme.onPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: divider.withValues(alpha: 0.8)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        showCheckmark: false,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: divider.withValues(alpha: 0.7)),
        ),
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        contentTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 13.5,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: divider.withValues(alpha: 0.7)),
        ),
        textStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        position: PopupMenuPosition.under,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF1E293B)
            : const Color(0xFF0F172A),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: scheme.primary,
        elevation: 8,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF243047) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          height: 1.3,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        waitDuration: const Duration(milliseconds: 350),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primary.withValues(alpha: 0.16),
        circularTrackColor: scheme.primary.withValues(alpha: 0.16),
        linearMinHeight: 4,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(8),
        thickness: WidgetStateProperty.all(7),
        thumbVisibility: WidgetStateProperty.all(false),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          final hovered =
              states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged);
          return scheme.onSurface.withValues(alpha: hovered ? 0.45 : 0.22);
        }),
        crossAxisMargin: 2,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.3),
        selectionHandleColor: scheme.primary,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        highlightElevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: scheme.error,
        textColor: scheme.onError,
        smallSize: 8,
        largeSize: 16,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        iconColor: scheme.primary,
        collapsedIconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        collapsedTextColor: scheme.onSurface,
      ),
      splashColor: scheme.primary.withValues(alpha: 0.1),
      highlightColor: scheme.primary.withValues(alpha: 0.06),
      hoverColor: scheme.primary.withValues(alpha: 0.05),
    );
  }
}
