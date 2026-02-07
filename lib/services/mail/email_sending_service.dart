import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class EmailSendingService {
  final String baseUrl;

  // Use 10.0.2.2 for Android emulator, localhost for iOS/Web/Desktop
  // This is a basic setup; in production, this should be in a config file.
  EmailSendingService({String? baseUrl}) 
      : baseUrl = baseUrl ?? (defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:3000/api' : 'http://localhost:3000/api');

  Future<Map<String, dynamic>> sendEmail({
    required String to,
    required String subject,
    String? text,
    String? html,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/send-email'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'to': to,
          'subject': subject,
          'text': text,
          'html': html,
        }),
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': 'Email sent successfully',
        };
      } else {
        final errorData = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorData['error'] ?? 'Failed to send email',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection error: $e',
      };
    }
  }
}
