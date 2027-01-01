import 'package:flutter/foundation.dart';

/// Central configurable brand & environment settings for RAAGA.
/// Change [defaultAppName] or pass `--dart-define=RAAGA_APP_NAME=...` at build time.
class AppConfig {
  static const String defaultAppName = String.fromEnvironment(
    'SWARAA_APP_NAME',
    defaultValue: 'SWARAA',
  );

  static const String tagline = 'Cinema • Melody • Soul';
  static const String teluguTagline = 'Your Personal Telugu Music Stage';

  /// Override at build/run time with:
  ///   --dart-define=SWARAA_API_URL=http://192.168.1.10:4000
  /// For Android emulator, `http://10.0.2.2:4000` points to host localhost.
  static String get defaultApiBaseUrl {
    const envUrl = String.fromEnvironment('SWARAA_API_URL', defaultValue: '');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost:4000';
    return defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:4000'
        : 'http://localhost:4000';
  }
}
