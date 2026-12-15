import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  static const String appName = 'ReadNext';
  static const String appTagline = 'Read. Manage. Move Forward.';
  static const String logoAssetPath = 'assets/images/readnext_logo.jpg';

  static const String apiBaseUrl = String.fromEnvironment(
    'READNEXT_API_URL',
    defaultValue: 'http://localhost:8086/api',
  );

  static const Duration networkTimeout = Duration(seconds: 12);
  static const Duration syncInterval = Duration(seconds: 45);
  static const int trashPurgeDays = 30;
  static const double maxContentWidth = 1360;

  static bool get isDesktopOrWeb =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;
}
