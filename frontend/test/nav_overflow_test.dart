import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  testWidgets(
    'MainShell navigation rail does not overflow when window height is small',
    (WidgetTester tester) async {
      // 376.8 - 48 header = 328.8
      await pumpReadNextApp(tester, size: const Size(800, 376.8));

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    },
  );
}
