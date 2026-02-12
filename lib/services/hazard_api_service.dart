import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

/// Fetches quarantined emails (HAZARD) from the backend GET /api/hazard.
/// Uses same base URL as inbox service: Android emulator 10.0.2.2:3000, else localhost:3000.
class HazardApiService {
  final String baseUrl;

  HazardApiService({String? baseUrl})
      : baseUrl = baseUrl ??
            (defaultTargetPlatform == TargetPlatform.android
                ? 'http://10.0.2.2:3000'
                : 'http://localhost:3000');

  /// GET /api/hazard — returns list of quarantined emails (QUARANTINED status).
  /// Response: { "emails": [ { id, sender, subject, body, status, risk_score, explanation, timestamp, urls, ... } ] }
  Future<List<Map<String, dynamic>>> getHazardEmails() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/hazard'),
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
        print('HazardApiService getHazardEmails error: $e');
      }
      return [];
    }
  }
}
