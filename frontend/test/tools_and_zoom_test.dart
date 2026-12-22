import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readnext/state/license_provider.dart';
import 'package:readnext/ui/screens/tools_hub_screen.dart';
import 'package:readnext/ui/widgets/dialogs/quick_tools_dialog.dart';
import 'package:readnext/ui/widgets/tools/merge_tool_view.dart';
import 'package:readnext/ui/widgets/tools/redact_tool_view.dart';
import 'package:readnext/ui/widgets/tools/small_tool_tile.dart';
import 'package:readnext/ui/widgets/tools/tools_catalog.dart';

Future<void> _pumpHub(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    const ProviderScope(child: MaterialApp(home: ToolsHubScreen())),
  );
  await tester.pumpAndSettle();
}

Finder _tileFor(String id) => find.byWidgetPredicate(
  (widget) => widget is SmallToolTile && widget.tool.id == id,
);

void main() {
  group('50-module checklist catalogue', () {
    test('exposes 35 Free + 15 Pro modules numbered 01-50', () {
      expect(ToolsCatalog.allTools.length, 50);
      expect(ToolsCatalog.freeTools.length, 35);
      expect(ToolsCatalog.proTools.length, 15);
      expect(
        ToolsCatalog.allTools.map((t) => t.number).toList(),
        List<int>.generate(50, (i) => i + 1),
      );
      expect(ToolsCatalog.allTools.map((t) => t.id).toSet().length, 50);
      expect(ToolsCatalog.byNumber(1)?.title, 'Dashboard & Home');
      expect(ToolsCatalog.byNumber(50)?.title, 'Enterprise Tools');
      expect(ToolsCatalog.byId('merge')?.isPro, isFalse);
      expect(ToolsCatalog.byId('smart_ocr')?.isPro, isTrue);
      expect(ToolsCatalog.freeTools.every((t) => t.number <= 35), isTrue);
      expect(ToolsCatalog.proTools.every((t) => t.number >= 36), isTrue);
    });
  });

  group('ToolsHubScreen and SmallToolTiles Tests', () {
    testWidgets('ToolsHubScreen shows all 50 modules with FREE/PRO badges', (
      WidgetTester tester,
    ) async {
      await _pumpHub(tester);

      // Verify title and count copy
      expect(find.text('ReadNext Tools Hub'), findsOneWidget);
      expect(find.text('All 50 modules · 35 Free + 15 Pro'), findsOneWidget);

      // All 50 ToolItem instances are rendered as SmallToolTile widgets
      expect(
        find.byType(SmallToolTile),
        findsNWidgets(ToolsCatalog.allTools.length),
      );
      expect(ToolsCatalog.allTools.length, 50);

      // Verify sample tools from across the checklist are visible
      expect(find.text('Dashboard & Home'), findsOneWidget);
      expect(find.text('Merge PDF'), findsOneWidget);
      expect(find.text('Split PDF'), findsOneWidget);
      expect(find.text('Compress PDF'), findsOneWidget);
      expect(find.text('Watermark'), findsOneWidget);
      expect(find.text('Repair PDF'), findsOneWidget);
      expect(
        find.text('Smart OCR (English / Hindi / Marathi)'),
        findsOneWidget,
      );
      expect(find.text('Redact & Secure Pro'), findsOneWidget);
      expect(find.text('Enterprise Tools'), findsOneWidget);

      // Tier badges: 35 FREE and 15 PRO tiles
      expect(find.text('FREE'), findsNWidgets(35));
      expect(find.text('PRO'), findsNWidgets(15));

      // Checklist numbers are rendered on the tiles
      expect(find.text('01'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
      expect(find.text('50'), findsOneWidget);
    });

    testWidgets('ToolsHubScreen filters by category, tier and search', (
      WidgetTester tester,
    ) async {
      await _pumpHub(tester);

      // Category filter: Optimize contains Compress PDF (Free) + Repair PDF (Pro)
      await tester.tap(find.text('Optimize'));
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(2));
      expect(find.text('Compress PDF'), findsOneWidget);
      expect(find.text('Repair PDF'), findsOneWidget);
      expect(find.text('Merge PDF'), findsNothing);

      // Back to All categories
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(50));

      // Tier filters
      await tester.tap(find.byKey(const Key('tools_tier_Pro')));
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(15));
      expect(find.text('Redact & Secure Pro'), findsOneWidget);
      expect(find.text('Merge PDF'), findsNothing);

      await tester.tap(find.byKey(const Key('tools_tier_Free')));
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(35));
      expect(find.text('Merge PDF'), findsOneWidget);
      expect(find.text('Redact & Secure Pro'), findsNothing);

      await tester.tap(find.byKey(const Key('tools_tier_All')));
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(50));

      // Search filter over code, title, description, category and tier
      await tester.enterText(find.byType(TextField), 'Merge PDF');
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(1));
      expect(
        find.descendant(
          of: find.byType(SmallToolTile),
          matching: find.text('Merge PDF'),
        ),
        findsOneWidget,
      );

      // Searching by checklist number finds the matching module
      await tester.enterText(find.byType(TextField), '44');
      await tester.pumpAndSettle();
      expect(find.byType(SmallToolTile), findsNWidgets(1));
      expect(find.text('Redact & Secure Pro'), findsOneWidget);
    });

    testWidgets(
      'QuickToolsDialog searches 50 modules, closes and opens the chosen tool',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () => QuickToolsDialog.show(context),
                      child: const Text('Open quick tools'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open quick tools'));
        await tester.pumpAndSettle();

        expect(find.text('All PDF Tools'), findsOneWidget);
        expect(find.text('50 modules · 35 Free + 15 Pro'), findsOneWidget);
        expect(find.byType(SmallToolTile), findsWidgets);
        expect(find.text('Dashboard & Home'), findsOneWidget);

        // Search by tier keyword finds the 15 Pro modules (first ones built)
        await tester.enterText(find.byType(TextField), 'paid premium');
        await tester.pumpAndSettle();
        expect(find.text('Dashboard & Home'), findsNothing);

        // Search by checklist number narrows to a single module
        await tester.enterText(find.byType(TextField), '44');
        await tester.pumpAndSettle();
        expect(find.byType(SmallToolTile), findsOneWidget);
        expect(find.text('Redact & Secure Pro'), findsOneWidget);

        // Search a Free module and open it — the dialog closes and the tool
        // opens through the surviving navigator overlay context.
        await tester.enterText(find.byType(TextField), 'Merge PDF');
        await tester.pumpAndSettle();
        expect(find.byType(SmallToolTile), findsOneWidget);
        await tester.tap(find.byType(SmallToolTile));
        await tester.pumpAndSettle();

        expect(find.byType(QuickToolsDialog), findsNothing);
        expect(find.byType(MergeToolView), findsOneWidget);
      },
    );
  });

  group('Free / Pro gating', () {
    testWidgets('Free users can open Free modules directly', (
      WidgetTester tester,
    ) async {
      await _pumpHub(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ToolsHubScreen)),
      );
      expect(container.read(licenseProvider).isPremium, isFalse);

      final mergeTile = _tileFor('merge');
      await tester.ensureVisible(mergeTile);
      await tester.pumpAndSettle();
      await tester.tap(mergeTile);
      await tester.pumpAndSettle();

      expect(find.byType(MergeToolView), findsOneWidget);
      expect(find.text('Unlock ReadNext Pro'), findsNothing);
    });

    testWidgets('Free users tapping a Pro module see the upgrade dialog', (
      WidgetTester tester,
    ) async {
      await _pumpHub(tester);

      await tester.tap(find.byKey(const Key('tools_tier_Pro')));
      await tester.pumpAndSettle();

      final redactTile = _tileFor('redact');
      await tester.ensureVisible(redactTile);
      await tester.pumpAndSettle();
      await tester.tap(redactTile);
      await tester.pumpAndSettle();

      // Upgrade dialog is shown and the module stays locked
      expect(find.text('Unlock ReadNext Pro'), findsOneWidget);
      expect(
        find.textContaining('44 · Redact & Secure Pro is a Pro module'),
        findsOneWidget,
      );
      expect(find.byType(RedactToolView), findsNothing);

      // Unlocking demo Pro closes the dialog and opens the module
      final demoButton = find.text('Instant Demo Premium (1-Click)');
      await tester.ensureVisible(demoButton);
      await tester.pumpAndSettle();
      await tester.tap(demoButton);
      await tester.pumpAndSettle();

      expect(find.byType(RedactToolView), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RedactToolView)),
      );
      expect(container.read(licenseProvider).isPremium, isTrue);
    });
  });
}
