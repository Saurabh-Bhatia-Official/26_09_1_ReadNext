import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readnext/app/app.dart';
import 'package:readnext/core/constants/module_catalog.dart';
import 'package:readnext/features/auth/login_screen.dart';
import 'package:readnext/features/auth/register_screen.dart';
import 'package:readnext/presentation/providers/app_providers.dart';

class _IdleAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(isRestoring: false);
}

void main() {
  test('Module catalog contains exactly 35 Free and 15 Pro modules (50 total)', () {
    expect(ModuleCatalog.allModules.length, 50);
    expect(ModuleCatalog.allModules.where((m) => !m.isPro).length, 35);
    expect(ModuleCatalog.allModules.where((m) => m.isPro).length, 15);
    expect(ModuleCatalog.allModules.map((m) => m.number).toSet().length, 50);
  });

  testWidgets('LoginScreen displays logo, username, password, login, demo, create account', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(_IdleAuthController.new)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Demo Version'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('RegisterScreen validates empty fields and password confirmation match', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(_IdleAuthController.new)],
        child: const MaterialApp(home: RegisterScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pump();
    expect(find.text('Username is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'reader_one');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.enterText(find.byType(TextFormField).at(2), 'mismatch');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('ReadNextApp renders cleanly on mobile, tablet, and desktop sizes without overflow', (tester) async {
    for (final size in const [Size(360, 740), Size(800, 1024), Size(1366, 768)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authProvider.overrideWith(_IdleAuthController.new)],
          child: const ReadNextApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    addTearDown(() => tester.view.resetPhysicalSize());
  });
}
