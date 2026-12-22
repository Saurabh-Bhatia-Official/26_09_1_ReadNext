import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readnext/core/constants/app_constants.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('ReadNext smoke test, dashboard, and navigation destinations', (
    WidgetTester tester,
  ) async {
    await pumpReadNextApp(tester, size: const Size(1280, 800));

    // Verify ReadNext app branding is visible
    expect(find.text(AppConstants.appName), findsWidgets);
    expect(find.text(AppConstants.appTagline), findsOneWidget);

    // Verify Quick Actions are present on the Home Dashboard
    expect(find.text('Quick Actions'), findsOneWidget);
    expect(find.text('Merge PDF'), findsOneWidget);
    expect(find.text('Split PDF'), findsOneWidget);
    expect(find.text('Compress PDF'), findsOneWidget);
    expect(find.text('Convert PDF'), findsOneWidget);
    expect(find.text('OCR Text'), findsOneWidget);

    // Verify all 50 modules are advertised on the dashboard
    expect(find.text('50'), findsWidgets);

    // Verify Navigation Rail items are present
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Tools'), findsOneWidget);
    expect(find.text('Viewer'), findsOneWidget);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Tap on 'Tools' in NavigationRail
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();

    // Verify Tools Hub has loaded with the 50-module checklist categories
    expect(find.text('ReadNext Tools Hub'), findsOneWidget);
    expect(find.text('All 50 modules · 35 Free + 15 Pro'), findsOneWidget);
    expect(find.text('Organize'), findsOneWidget);
    expect(find.text('Optimize'), findsOneWidget);
    expect(find.text('Viewer & Annotate'), findsOneWidget);
    expect(find.text('Convert'), findsOneWidget);
    expect(find.text('Edit & Security'), findsOneWidget);
  });
}
