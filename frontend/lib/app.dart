import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'state/settings_provider.dart';
import 'ui/screens/auth_gate.dart';
import 'ui/screens/splash_screen.dart';

class ReadNextApp extends ConsumerWidget {
  final bool skipSplash;

  const ReadNextApp({super.key, this.skipSplash = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    // Resolve the "System" theme mode against the platform brightness.
    final platformBrightness = MediaQueryData.fromView(
      View.of(context),
    ).platformBrightness;
    final AppThemeMode effectiveMode = settings.themeMode == AppThemeMode.system
        ? (platformBrightness == Brightness.dark
              ? AppThemeMode.corporate
              : AppThemeMode.light)
        : settings.themeMode;

    final selectedTheme = AppTheme.themeFor(
      effectiveMode,
      accent: settings.accent,
    );

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: selectedTheme,
      themeAnimationDuration: const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeOutCubic,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(settings.textScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: skipSplash ? const AuthGate() : const SplashScreen(),
    );
  }
}
