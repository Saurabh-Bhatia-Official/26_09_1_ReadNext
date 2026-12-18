import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readnext/core/config/app_config.dart';

void main() {
  test('uses the Android emulator host for the default API URL', () {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = previousPlatform;
    });

    expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:8086/api');
  });
}
