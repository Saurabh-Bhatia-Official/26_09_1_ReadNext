import 'package:material_ui/material_ui.dart';

enum AppThemePreset {
  light('Light', Color(0xFF1D4ED8), Brightness.light),
  dark('Dark', Color(0xFF3B82F6), Brightness.dark),
  sepia('Sepia', Color(0xFF92400E), Brightness.light),
  indigo('Indigo Pro', Color(0xFF4F46E5), Brightness.light),
  emerald('Forest Mint', Color(0xFF059669), Brightness.light);

  const AppThemePreset(this.label, this.seedColor, this.brightness);
  final String label;
  final Color seedColor;
  final Brightness brightness;
}

class AppTheme {
  AppTheme._();

  static ThemeData build(AppThemePreset preset, {Color? customSeed, double fontScale = 1.0}) {
    final seed = customSeed ?? preset.seedColor;
    final isDark = preset == AppThemePreset.dark;
    final isSepia = preset == AppThemePreset.sepia;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: preset.brightness,
      surface: isDark
          ? const Color(0xFF0F172A)
          : isSepia
              ? const Color(0xFFF6EFE0)
              : const Color(0xFFF8FAFC),
    );

    final cardColor = isDark
        ? const Color(0xFF1E293B)
        : isSepia
            ? const Color(0xFFFDF8EC)
            : Colors.white;

    final borderColor = isDark
        ? const Color(0xFF334155)
        : isSepia
            ? const Color(0xFFE5D7BD)
            : const Color(0xFFE2E8F0);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      textTheme: ThemeData(brightness: preset.brightness).textTheme.apply(
            fontSizeFactor: fontScale.clamp(0.85, 1.25),
          ),
    );
  }
}
