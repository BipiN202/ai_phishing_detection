import 'package:flutter/foundation.dart';

class ApiConfig {
  // Set at build/run time:
  // flutter run --dart-define=BACKEND_URL=https://your-backend.onrender.com
  static const String _definedBaseUrl = String.fromEnvironment('BACKEND_URL');

  static String get baseUrl {
    if (_definedBaseUrl.isNotEmpty) {
      return _definedBaseUrl;
    }
    return defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';
  }
}
