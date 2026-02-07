import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/email_message.dart';
import '../../models/attachment.dart';
import '../../utils/url_extractor.dart';
import '../../utils/mime_decoder.dart';
import '../auth/google_auth_service.dart';

/// Gmail API service for fetching and managing emails via Google
/// 
/// Handles:
/// - Fetching inbox messages
/// - Retrieving full message content
/// - Parsing and normalizing messages
/// - Extracting URLs and attachments
/// - Gmail watch() notifications (stub)
class GmailApiService {
  GmailApiService._privateConstructor();
  static final GmailApiService instance = GmailApiService._privateConstructor();

  final GoogleAuthService _authService = GoogleAuthService.instance;
  final _baseUrl = 'https://www.googleapis.com/gmail/v1/users/me';

  /// Fetch inbox message list
  /// Returns list of message IDs from inbox
  Future<List<String>> fetchInboxMessageIds({int maxResults = 20}) async {
    try {
      final token = await _authService.getAccessToken();
      if (token == null) throw Exception('Not authenticated');

      final url = Uri.parse(
        '$_baseUrl/messages?labelIds=INBOX&maxResults=$maxResults&q=',
      );

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final messages = data['messages'] as List?;
        if (messages == null) return [];
        return messages.map((m) => (m['id'] as String)).toList();
      } else {
        throw Exception('Gmail API error: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Fetch full message details
  /// Returns complete message including headers and body
  Future<Map<String, dynamic>> fetchFullMessage(String messageId) async {
    try {
      final token = await _authService.getAccessToken();
      if (token == null) throw Exception('Not authenticated');

      final url = Uri.parse('$_baseUrl/messages/$messageId?format=full');

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Gmail API error: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Parse Gmail message response into unified EmailMessage model
  EmailMessage parseMessage(Map<String, dynamic> gmailMessage) {
    final id = gmailMessage['id'] as String? ?? '';
    final payload = gmailMessage['payload'] as Map<String, dynamic>? ?? {};
    final headers = payload['headers'] as List? ?? [];

    String from = '', subject = '', snippet = '';
    for (final h in headers) {
      final name = (h['name'] as String).toLowerCase();
      final value = h['value'] as String? ?? '';
      if (name == 'from') from = value;
      if (name == 'subject') subject = value;
    }

    snippet = (gmailMessage['snippet'] as String?) ?? '';

    // Extract body
    String bodyPlain = '';
    String? bodyHtml;
    _extractBodyFromPayload(payload, (plain, html) {
      bodyPlain = plain;
      bodyHtml = html;
    });

    // Extract URLs
    final urls = UrlExtractor.extractUrls(bodyPlain);

    // Extract attachments
    final attachments = _extractAttachments(payload);

    return EmailMessage(
      id: id,
      provider: 'gmail',
      from: from,
      subject: subject,
      bodyPlain: MimeDecoder.cleanEmailBody(bodyPlain),
      bodyHtml: bodyHtml,
      date: _parseEmailDate(headers),
      snippet: snippet,
      urls: urls,
      attachments: attachments,
      providerMessageId: gmailMessage['id'],
    );
  }

  /// Extract body (plain and HTML) from Gmail payload structure
  void _extractBodyFromPayload(
    Map<String, dynamic> payload,
    Function(String, String?) onExtract,
  ) {
    String plainText = '';
    String? htmlText;

    // Check for direct body
    if (payload['body']?['data'] != null) {
      final data = payload['body']['data'] as String;
      final mimeType = payload['mimeType'] as String? ?? 'text/plain';
      if (mimeType.contains('text/plain')) {
        plainText = MimeDecoder.decodeBase64Url(data);
      } else if (mimeType.contains('text/html')) {
        htmlText = MimeDecoder.decodeBase64Url(data);
        plainText = MimeDecoder.stripHtml(htmlText);
      }
    }

    // Check for multipart
    if (payload['parts'] != null) {
      final parts = payload['parts'] as List;
      for (final part in parts) {
        final mimeType = part['mimeType'] as String? ?? '';
        final body = part['body'] as Map?;

        if (body != null && body['data'] != null) {
          final data = body['data'] as String;
          if (mimeType.contains('text/plain') && plainText.isEmpty) {
            plainText = MimeDecoder.decodeBase64Url(data);
          } else if (mimeType.contains('text/html') && htmlText == null) {
            htmlText = MimeDecoder.decodeBase64Url(data);
            if (plainText.isEmpty) {
              plainText = MimeDecoder.stripHtml(htmlText);
            }
          }
        }
      }
    }

    onExtract(plainText, htmlText);
  }

  /// Extract attachments from Gmail payload
  List<Attachment> _extractAttachments(Map<String, dynamic> payload) {
    final attachments = <Attachment>[];

    final parts = payload['parts'] as List?;
    if (parts == null) return attachments;

    for (final part in parts) {
      final filename = part['filename'] as String?;
      if (filename == null || filename.isEmpty) continue;

      final mimeType = part['mimeType'] as String? ?? 'application/octet-stream';
      final body = part['body'] as Map?;
      final attachmentId = body?['attachmentId'] as String?;

      if (attachmentId != null) {
        attachments.add(
          Attachment(
            id: attachmentId,
            mimeType: mimeType,
            filename: filename,
            sizeBytes: (body?['size'] as int?) ?? 0,
            downloadUrl: '$_baseUrl/messages/{messageId}/attachments/$attachmentId',
          ),
        );
      }
    }

    return attachments;
  }

  /// Parse email date from headers
  DateTime _parseEmailDate(List headers) {
    for (final h in headers) {
      if ((h['name'] as String).toLowerCase() == 'date') {
        try {
          return DateTime.parse(h['value'] as String);
        } catch (e) {
          return DateTime.now();
        }
      }
    }
    return DateTime.now();
  }

  /// Watch for new messages using Gmail watch API (stub)
  /// Requires setting up push notifications with Pub/Sub
  Future<void> setupWatch() async {
    // TODO: Implement Gmail watch() with Cloud Pub/Sub
    // 1. Create Pub/Sub topic and subscription
    // 2. Call users/me/watch with topicName
    // 3. Set up listener for notifications
  }

  /// Stop watching for messages
  Future<void> stopWatch() async {
    // TODO: Implement stop watch
  }
}
