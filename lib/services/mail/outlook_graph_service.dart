import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../models/email_message.dart';
import '../../models/attachment.dart';
import '../../utils/url_extractor.dart';
import '../auth/microsoft_auth_service.dart';

/// Microsoft Graph API client for Office365/Outlook/Hotmail email access
/// 
/// Endpoints documented at: https://docs.microsoft.com/en-us/graph/api/overview
class OutlookGraphService {
  OutlookGraphService._privateConstructor();
  static final OutlookGraphService instance = OutlookGraphService._privateConstructor();

  static const String graphEndpoint = 'https://graph.microsoft.com/v1.0';
  final MicrosoftAuthService _auth = MicrosoftAuthService.instance;

  /// Fetch message IDs from Outlook inbox
  /// 
  /// GET /me/mailFolders/inbox/messages
  Future<List<String>> fetchInboxMessageIds({
    int maxResults = 20,
    String? filter,
  }) async {
    try {
      final accessToken = await _auth.getAccessToken();
      if (accessToken == null) throw Exception('Not authenticated');

      final queryParams = {
        '\$top': maxResults.toString(),
        '\$select': 'id',
        '\$orderby': 'receivedDateTime desc',
      };

      if (filter != null) {
        queryParams['\$filter'] = filter;
      }

      final uri = Uri.parse('$graphEndpoint/me/mailFolders/inbox/messages')
          .replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        // Token expired, try refresh
        await _auth.refreshToken();
        return fetchInboxMessageIds(maxResults: maxResults, filter: filter);
      }

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch messages: ${response.statusCode}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final messages = json['value'] as List<dynamic>;
      
      return messages
          .map((msg) => msg['id'] as String)
          .toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Fetch full message from Outlook
  /// 
  /// GET /me/messages/{id}
  Future<Map<String, dynamic>> fetchFullMessage(String messageId) async {
    try {
      final accessToken = await _auth.getAccessToken();
      if (accessToken == null) throw Exception('Not authenticated');

      final uri = Uri.parse('$graphEndpoint/me/messages/$messageId');

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 401) {
        await _auth.refreshToken();
        return fetchFullMessage(messageId);
      }

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch message: ${response.statusCode}');
      }

      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      rethrow;
    }
  }

  /// Parse Microsoft Graph email response to EmailMessage
  EmailMessage parseMessage(Map<String, dynamic> graphResponse) {
    final id = graphResponse['id'] as String;
    final subject = graphResponse['subject'] as String? ?? '(No subject)';
    final bodyContent = graphResponse['bodyPreview'] as String? ?? '';
    final from = graphResponse['from'] as Map<String, dynamic>?;
    final fromEmail = from?['emailAddress']?['address'] as String? ?? '';
    final fromName = from?['emailAddress']?['name'] as String? ?? '';
    final receivedDateTime = graphResponse['receivedDateTime'] as String?;
    final isRead = graphResponse['isRead'] as bool? ?? false;
    final isStarred = graphResponse['flag']?['flagStatus'] == 'flagged';
    final categories = graphResponse['categories'] as List<dynamic>? ?? [];

    // Extract URLs from body and subject
    final urls = UrlExtractor.extractUrls('$subject $bodyContent');

    // Parse date
    final date = _parseEmailDate(receivedDateTime);

    // Extract attachments (TODO: fetch attachment details)
    final attachments = <Attachment>[];
    final hasAttachments = graphResponse['hasAttachments'] as bool? ?? false;
    if (hasAttachments) {
      // TODO: Fetch full attachments using /me/messages/{id}/attachments
    }

    return EmailMessage(
      id: id,
      provider: 'outlook',
      from: fromEmail,
      fromName: fromName,
      subject: subject,
      bodyPlain: bodyContent,
      bodyHtml: graphResponse['bodyPreview'] ?? '',
      date: date,
      snippet: bodyContent.length > 100 
          ? bodyContent.substring(0, 100) 
          : bodyContent,
      urls: urls,
      attachments: attachments,
      isRead: isRead,
      isStarred: isStarred,
      labels: categories.cast<String>().toList(),
      threadId: graphResponse['conversationId'] as String?,
      providerMessageId: id,
    );
  }

  /// Extract attachments from Outlook message
  /// 
  /// GET /me/messages/{id}/attachments
  Future<List<Attachment>> fetchAttachments(String messageId) async {
    try {
      final accessToken = await _auth.getAccessToken();
      if (accessToken == null) throw Exception('Not authenticated');

      final uri = Uri.parse('$graphEndpoint/me/messages/$messageId/attachments');

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        return [];
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final attachments = json['value'] as List<dynamic>? ?? [];

      return attachments.map((att) {
        return Attachment(
          id: att['id'] as String,
          mimeType: att['contentType'] as String? ?? 'application/octet-stream',
          filename: att['name'] as String,
          sizeBytes: att['size'] as int? ?? 0,
          downloadUrl: null, // TODO: Implement download URL generation
        );
      }).toList();
    } catch (e) {
      return [];
    }
  }

  /// Parse RFC 2822 email date
  DateTime _parseEmailDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) {
      return DateTime.now();
    }

    try {
      return DateTime.parse(dateString).toLocal();
    } catch (e) {
      return DateTime.now();
    }
  }

  /// Setup delta query for incremental sync (TODO)
  /// 
  /// Graph delta queries allow fetching only changed messages
  /// instead of syncing entire inbox each time
  Future<void> setupDeltaSync(String? deltaToken) async {
    // TODO: Implement delta query
    // GET /me/mailFolders/inbox/messages/delta
    // Use deltaToken parameter to get only new messages
    // Store returned deltaToken for next sync
  }

  /// Setup change notification webhook (TODO)
  /// 
  /// Webhooks allow receiving notifications when emails arrive
  /// instead of polling
  Future<void> setupChangeNotification() async {
    // TODO: Implement subscription creation
    // POST /subscriptions
    // POST /subscriptions/{id}/microsoft.graph.reauthorize when token changes
  }
}
