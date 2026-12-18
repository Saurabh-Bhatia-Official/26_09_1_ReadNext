import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/themes/app_theme.dart';
import '../core/widgets/readnext_logo.dart';
import '../features/auth/login_screen.dart';
import '../presentation/navigation/main_shell.dart';
import '../presentation/providers/app_providers.dart';

class ReadNextApp extends ConsumerWidget {
  const ReadNextApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final auth = ref.watch(authProvider);

    return MaterialApp(
      title: 'ReadNext',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(
        appearance.preset,
        customSeed: appearance.customSeedColor,
        fontScale: appearance.fontScale,
      ),
      home: auth.isRestoring
          ? const _SplashScreen()
          : auth.isAuthenticated
              ? const MainShell()
              : const LoginScreen(),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReadNextLogo(height: 60),
            SizedBox(height: 20),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
