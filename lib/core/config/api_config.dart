import 'package:flutter/foundation.dart';

class ApiConfig {
  // Set at build/run time:
  // flutter run --dart-define=BACKEND_URL=https://your-backend.onrender.com
  // Physical phone/tablet: use your PC LAN IP or ngrok, e.g. BACKEND_URL=http://192.168.1.5:3000
  static const String _definedBaseUrl = String.fromEnvironment('BACKEND_URL');

  static String get baseUrl {
    if (_definedBaseUrl.isNotEmpty) {
      return _definedBaseUrl;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    // Web on Windows/Chrome often fails with "localhost" (IPv6 ::1 vs IPv4); 127.0.0.1 is reliable.
    if (kIsWeb) {
      return 'http://127.0.0.1:3000';
    }
    return 'http://localhost:3000';
  }
}
