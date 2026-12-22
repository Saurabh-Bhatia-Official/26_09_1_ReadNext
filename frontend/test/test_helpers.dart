import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readnext/app.dart';
import 'package:readnext/state/auth_provider.dart';

/// Pumps the real ReadNext app wired to in-memory auth storage so tests never
/// touch the platform database. By default the user is signed in through the
/// one-click Demo account (which also unlocks Pro).
Future<ProviderContainer> pumpReadNextApp(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
  bool skipSplash = true,
  bool signIn = true,
  bool demo = true,
  InMemoryAuthStorage? storage,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final authStorage = storage ?? InMemoryAuthStorage();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authStorageProvider.overrideWithValue(authStorage)],
      child: ReadNextApp(skipSplash: skipSplash),
    ),
  );
  await tester.pumpAndSettle();

  final container = ProviderScope.containerOf(
    tester.element(find.byType(ReadNextApp)),
    listen: false,
  );
  if (signIn && !container.read(authProvider).isAuthenticated) {
    if (demo) {
      await container.read(authProvider.notifier).enterDemo();
    } else {
      await container
          .read(authProvider.notifier)
          .register('tester', 'secret123', confirmPassword: 'secret123');
    }
    await tester.pumpAndSettle();
  }
  return container;
}
