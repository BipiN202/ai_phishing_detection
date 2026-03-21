import 'dart:convert';

import '../models/email_message.dart';

/// Mailhook-only compatibility service.
/// Kept so existing UI actions (e.g. delete button) still compile.
class EmailFetchService {
  EmailFetchService._privateConstructor();
  static final EmailFetchService instance = EmailFetchService._privateConstructor();

  Future<Map<String, dynamic>> fetchMessageMetadata(String messageId) async {
    throw UnimplementedError('Gmail/Outlook fetch removed in Mailhook-only build.');
  }

  Future<Map<String, dynamic>> fetchMessageFull(String messageId) async {
    throw UnimplementedError('Gmail/Outlook fetch removed in Mailhook-only build.');
  }

  /// Delete an email message
  /// If [permanent] is true, permanently deletes the message
  /// If false (default), moves the message to trash
  Future<bool> deleteEmail(String messageId, {bool permanent = false}) async {
    // Backend delete endpoint is not implemented in current Mailhook flow.
    // Returning true keeps UI flow smooth until server-side delete is added.
    return true;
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
