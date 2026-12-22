import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readnext/core/constants/readnext_modules.dart';
import 'package:readnext/state/license_provider.dart';
import 'package:readnext/ui/screens/enterprise_tools_screen.dart';
import 'package:readnext/ui/screens/login_screen.dart';
import 'package:readnext/ui/screens/main_shell.dart';
import 'package:readnext/ui/widgets/tools/merge_tool_view.dart';
import 'package:readnext/ui/widgets/tools/small_tool_tile.dart';
import 'package:readnext/ui/widgets/tools/tools_catalog.dart';

import 'test_helpers.dart';

Finder _tileFor(String id) => find.byWidgetPredicate(
  (widget) => widget is SmallToolTile && widget.tool.id == id,
);

/// Pumps a few frames so route and dialog transitions finish without waiting
/// for screens that keep a loading spinner alive in the test environment.
Future<void> _pumpTransitions(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _openToolsTab(WidgetTester tester) async {
  final railTools = find.descendant(
    of: find.byType(NavigationRail),
    matching: find.text('Tools'),
  );
  expect(railTools, findsOneWidget);
  await tester.tap(railTools);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('50-module catalogue completeness', () {
    test('lists 35 Free + 15 Pro modules numbered 01-50 with unique ids', () {
      final all = ReadNextCatalog.all;
      expect(all.length, 50);
      final free = ReadNextCatalog.freeModules;
      final pro = ReadNextCatalog.proModules;
      expect(free.length, 35);
      expect(pro.length, 15);
      expect(
        all.map((m) => m.number).toList(),
        List.generate(50, (i) => i + 1),
      );
      expect(all.map((m) => m.id).toSet().length, 50);
      expect(free.every((m) => m.number <= 35 && !m.isPro), isTrue);
      expect(pro.every((m) => m.number >= 36 && m.isPro), isTrue);
      expect(all.map((m) => m.code).toList(), [
        for (int i = 1; i <= 50; i++) i.toString().padLeft(2, '0'),
      ]);
      expect(all.every((m) => m.title.trim().isNotEmpty), isTrue);
      expect(all.every((m) => m.description.trim().isNotEmpty), isTrue);
      expect(
        all.every((m) => ReadNextCatalog.categories.contains(m.category)),
        isTrue,
      );
      expect(ReadNextCatalog.byNumber(1)?.id, 'dashboard');
      expect(ReadNextCatalog.byNumber(50)?.id, 'enterprise');
      expect(ReadNextCatalog.byId('merge')?.isPro, isFalse);
      expect(ReadNextCatalog.byId('smart_ocr')?.isPro, isTrue);
      expect(ReadNextCatalog.byNumber(0), isNull);
      expect(ReadNextCatalog.byNumber(51), isNull);
      expect(ReadNextCatalog.byId('missing'), isNull);
    });

    test('ToolsCatalog mirrors the checklist one-to-one', () {
      expect(ToolsCatalog.allTools.length, 50);
      expect(ToolsCatalog.freeTools.length, 35);
      expect(ToolsCatalog.proTools.length, 15);
      expect(ToolsCatalog.categories, ReadNextCatalog.categories);
      for (var i = 0; i < 50; i++) {
        final module = ReadNextCatalog.all[i];
        final tool = ToolsCatalog.allTools[i];
        expect(tool.number, module.number);
        expect(tool.id, module.id);
        expect(tool.title, module.title);
        expect(tool.category, module.category);
        expect(tool.isPro, module.isPro);
        expect(tool.code, module.code);
        expect(tool.tierLabel, module.isPro ? 'PRO' : 'FREE');
        expect(tool.searchText, contains(tool.code));
        expect(tool.searchText, contains(tool.title.toLowerCase()));
        expect(tool.searchText, contains(module.isPro ? 'pro' : 'free'));
        expect(ToolsCatalog.byId(tool.id)?.number, tool.number);
        expect(ToolsCatalog.byNumber(tool.number)?.id, tool.id);
      }
      expect(ToolsCatalog.byNumber(0), isNull);
      expect(ToolsCatalog.byNumber(51), isNull);
      expect(ToolsCatalog.byId('does_not_exist'), isNull);
    });

    test('pricing plans cover Free, Monthly, Annual and Lifetime', () {
      final plans = {for (final p in ReadNextCatalog.plans) p.id: p};
      expect(
        plans.keys,
        containsAll(['free', 'monthly', 'annual', 'lifetime']),
      );
      expect(plans['free']!.price, '₹0');
      expect(plans['monthly']!.price, '₹149');
      expect(plans['annual']!.price, '₹999');
      expect(plans['annual']!.isPopular, isTrue);
      expect(plans['lifetime']!.price, '₹2,499');
    });
  });

  group('Free vs Pro module access in the full app', () {
    testWidgets('Free user opening Merge PDF gets the working merge tool', (
      WidgetTester tester,
    ) async {
      final container = await pumpReadNextApp(
        tester,
        size: const Size(1280, 900),
        signIn: true,
        demo: false,
      );
      expect(container.read(licenseProvider).isPremium, isFalse);

      await _openToolsTab(tester);
      await tester.tap(find.byKey(const Key('tools_tier_Free')));
      await tester.pumpAndSettle();

      final mergeTile = _tileFor('merge');
      await tester.ensureVisible(mergeTile);
      await tester.pumpAndSettle();
      await tester.tap(mergeTile);
      await tester.pumpAndSettle();

      expect(find.byType(MergeToolView), findsOneWidget);
      expect(find.text('Unlock ReadNext Pro'), findsNothing);
    });

    testWidgets(
      'Free user is blocked on a Pro module and can unlock demo Pro',
      (WidgetTester tester) async {
        final container = await pumpReadNextApp(
          tester,
          size: const Size(1280, 900),
          signIn: true,
          demo: false,
        );
        expect(container.read(licenseProvider).isPremium, isFalse);

        await _openToolsTab(tester);
        await tester.tap(find.byKey(const Key('tools_tier_Pro')));
        await tester.pumpAndSettle();

        final enterpriseTile = _tileFor('enterprise');
        await tester.ensureVisible(enterpriseTile);
        await tester.pumpAndSettle();
        await tester.tap(enterpriseTile);
        await tester.pumpAndSettle();

        // Upgrade dialog appears and the Pro screen is NOT opened yet.
        expect(find.text('Unlock ReadNext Pro'), findsOneWidget);
        expect(
          find.textContaining('50 · Enterprise Tools is a Pro module'),
          findsOneWidget,
        );
        expect(find.byType(EnterpriseToolsScreen), findsNothing);

        // One-click demo Pro unlocks the license, closes the dialog and opens
        // the module that was originally requested.
        final demoButton = find.text('Instant Demo Premium (1-Click)');
        await tester.ensureVisible(demoButton);
        await tester.pumpAndSettle();
        await tester.tap(demoButton);
        // EnterpriseToolsScreen starts with a brief loading spinner while it
        // reads its policies, so advance past the dialog/route transitions with
        // explicit pumps instead of pumpAndSettle.
        await _pumpTransitions(tester);

        expect(container.read(licenseProvider).isPremium, isTrue);
        expect(find.byType(EnterpriseToolsScreen), findsOneWidget);
      },
    );

    testWidgets('Demo user opens Pro modules without any upgrade dialog', (
      WidgetTester tester,
    ) async {
      final container = await pumpReadNextApp(
        tester,
        size: const Size(1280, 900),
      );
      expect(container.read(licenseProvider).isPremium, isTrue);

      await _openToolsTab(tester);
      await tester.tap(find.byKey(const Key('tools_tier_Pro')));
      await tester.pumpAndSettle();

      final enterpriseTile = _tileFor('enterprise');
      await tester.ensureVisible(enterpriseTile);
      await tester.pumpAndSettle();
      await tester.tap(enterpriseTile);
      await _pumpTransitions(tester);

      expect(find.byType(EnterpriseToolsScreen), findsOneWidget);
      expect(find.text('Unlock ReadNext Pro'), findsNothing);
    });

    testWidgets('Logging out of a Free account returns to the login screen', (
      WidgetTester tester,
    ) async {
      final container = await pumpReadNextApp(
        tester,
        size: const Size(1280, 900),
        signIn: true,
        demo: false,
      );
      expect(find.byType(MainShell), findsOneWidget);

      await tester.tap(find.byTooltip('Account & plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(find.byType(MainShell), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(container.read(licenseProvider).isPremium, isFalse);
    });
  });
}
