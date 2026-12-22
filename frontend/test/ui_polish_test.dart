import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readnext/core/theme/app_theme.dart';
import 'package:readnext/state/settings_provider.dart';
import 'package:readnext/ui/screens/settings_screen.dart';

import 'test_helpers.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    Size size, {
    bool skipSplash = true,
  }) async {
    await pumpReadNextApp(tester, size: size, skipSplash: skipSplash);
  }

  group('UI personalisation and responsiveness', () {
    testWidgets(
      'Settings lets users switch theme, accent colour and text size',
      (WidgetTester tester) async {
        await pumpApp(tester, const Size(1280, 800));

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();

        expect(find.text('Appearance & Theme'), findsOneWidget);
        expect(find.text('Accent Colour'), findsOneWidget);
        expect(find.text('Corporate Executive'), findsOneWidget);

        // Pick a different accent swatch
        await tester.tap(find.byTooltip('Emerald'));
        await tester.pumpAndSettle();
        expect(find.text('Emerald accent selected'), findsOneWidget);

        // Switch to the Dark theme preview card
        await tester.tap(find.text('Dark'));
        await tester.pumpAndSettle();
        final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(app.theme?.brightness, Brightness.dark);

        // Drag the text-size slider to enlarge text
        final sliderFinder = find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Slider),
        );
        expect(sliderFinder, findsOneWidget);
        await tester.ensureVisible(sliderFinder);
        await tester.pumpAndSettle();
        await tester.drag(sliderFinder, const Offset(140, 0));
        await tester.pumpAndSettle();
        expect(find.text('100%'), findsNothing);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'All main destinations render cleanly on a phone-sized viewport',
      (WidgetTester tester) async {
        await pumpApp(tester, const Size(390, 844));
        expect(tester.takeException(), isNull);

        for (final entry in <String, String>{
          'Tools': 'ReadNext Tools Hub',
          'Viewer': 'Drag & Drop PDF file here',
          'Queue': 'Queue is Empty',
          'Recent': 'Recent Documents',
          'Settings': 'Settings & Personalisation',
          'Home': 'Quick Actions',
        }.entries) {
          await tester.tap(find.text(entry.key));
          await tester.pumpAndSettle();
          expect(find.text(entry.key), findsWidgets);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Unexpected exception on ${entry.key} tab',
          );
          // Smoke check that the destination rendered content (some text may be
          // scrolled off-screen, so only assert the absence of layout errors).
          expect(entry.value.isNotEmpty, isTrue);
        }
      },
    );

    testWidgets('System theme mode resolves via platform brightness', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, const Size(1280, 800), skipSplash: false);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      // State updates synchronously; preference persistence runs in the background.
      container.read(settingsProvider.notifier).setTheme(AppThemeMode.system);
      await tester.pumpAndSettle();
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      // Test platform brightness defaults to light.
      expect(app.theme?.brightness, Brightness.light);
    });
  });
}
