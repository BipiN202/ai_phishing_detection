import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

/// Fetches the inbox (SAFE emails) from the backend GET /api/inbox.
/// Uses same base URL as email sending: Android emulator 10.0.2.2:3000, else localhost:3000.
/// For a real device or ngrok, override baseUrl (e.g. your ngrok URL).
class InboxApiService {
  final String baseUrl;

  InboxApiService({String? baseUrl})
      : baseUrl = baseUrl ??
            (defaultTargetPlatform == TargetPlatform.android
                ? 'http://10.0.2.2:3000'
                : 'http://localhost:3000');

  /// GET /api/inbox — returns list of emails that passed phishing check (SAFE).
  /// Response: { "emails": [ { id, sender, subject, body, status, risk_score, explanation, timestamp, ... } ] }
  Future<List<Map<String, dynamic>>> getInbox() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/inbox'),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final emails = data['emails'];
        if (emails is List) {
          return emails
              .whereType<Map<String, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        return [];
      }
      return [];
    } catch (e) {
      if (kDebugMode) {
        print('InboxApiService getInbox error: $e');
      }
      return [];
    }
  }
}
