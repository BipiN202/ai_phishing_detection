import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/email_message.dart';
import 'gmail_auth_service.dart';

/// EmailFetchService
/// - Responsible for calling Gmail REST API to fetch message metadata and bodies.
/// - Uses OAuth access token from GmailAuthService.
class EmailFetchService {
  EmailFetchService._privateConstructor();
  static final EmailFetchService instance = EmailFetchService._privateConstructor();

  final GmailAuthService _auth = GmailAuthService.instance;

  Future<Map<String, dynamic>> _get(String url) async {
    final token = await _auth.getAccessToken();
    if (token == null) throw StateError('No access token available');
    final res = await http.get(Uri.parse(url), headers: {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    });
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw http.ClientException('Gmail API GET failed: ${res.statusCode} ${res.body}');
  }

  Future<Map<String, dynamic>> fetchMessageMetadata(String messageId) async {
    final url = 'https://www.googleapis.com/gmail/v1/users/me/messages/$messageId?format=metadata&metadataHeaders=From&metadataHeaders=Subject';
    return _get(url);
  }

  Future<Map<String, dynamic>> fetchMessageFull(String messageId) async {
    final url = 'https://www.googleapis.com/gmail/v1/users/me/messages/$messageId?format=full';
    return _get(url);
  }

  /// Delete an email message
  /// If [permanent] is true, permanently deletes the message
  /// If false (default), moves the message to trash
  Future<bool> deleteEmail(String messageId, {bool permanent = false}) async {
    try {
      final token = await _auth.getAccessToken();
      if (token == null) throw StateError('No access token available');
      
      final url = permanent
          ? 'https://www.googleapis.com/gmail/v1/users/me/messages/$messageId'
          : 'https://www.googleapis.com/gmail/v1/users/me/messages/$messageId/trash';
      
      final res = await http.delete(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return true;
      }
      throw http.ClientException('Gmail API DELETE failed: ${res.statusCode} ${res.body}');
    } catch (e) {
      print('Error deleting email: $e');
      return false;
    }
  }

  String _decodeBase64UrlSafe(String input) {
    // Gmail uses URL-safe base64 with - and _
    String normalized = input.replaceAll('-', '+').replaceAll('_', '/');
    while (normalized.length % 4 != 0) {
      normalized += '=';
    }
    final bytes = base64.decode(normalized);
    return utf8.decode(bytes);
  }

  /// Parse message payload to EmailMessage
  EmailMessage parseMessage(Map<String, dynamic> fullMessage) {
    final id = fullMessage['id'] as String? ?? '';
    String subject = '';
    String from = '';
    String bodyText = '';

    final payload = fullMessage['payload'] as Map<String, dynamic>?;
    if (payload != null) {
      final headers = payload['headers'] as List<dynamic>? ?? [];
      for (final h in headers) {
        final name = (h['name'] as String).toLowerCase();
        final value = h['value'] as String? ?? '';
        if (name == 'subject') subject = value;
        if (name == 'from') from = value;
      }

      // Walk parts to find text/plain or text/html
      if (payload['body'] != null && (payload['body']['data'] != null)) {
        bodyText = _decodeBase64UrlSafe(payload['body']['data']);
      } else if (payload['parts'] != null) {
        for (final p in payload['parts'] as List<dynamic>) {
          final mime = p['mimeType'] as String? ?? '';
          final b = p['body'] as Map<String, dynamic>?;
          if (b != null && b['data'] != null) {
            final decoded = _decodeBase64UrlSafe(b['data'] as String);
            if (mime == 'text/plain') {
              bodyText += decoded;
            } else if (mime == 'text/html' && bodyText.isEmpty) {
              bodyText += decoded; // fallback
            }
          }
        }
      }
    }

    // Extract URLs (simple regex)
    final urlRegex = RegExp(r'https?://\S+');
    final urls = urlRegex.allMatches(bodyText).map((m) => m.group(0)!).toList();

    return EmailMessage(
      id: id,
      provider: 'generic',
      from: from,
      subject: subject,
      bodyPlain: bodyText,
      date: DateTime.now(),
      snippet: bodyText.length > 100 ? bodyText.substring(0, 100) : bodyText,
      urls: urls,
    );
  }
}
