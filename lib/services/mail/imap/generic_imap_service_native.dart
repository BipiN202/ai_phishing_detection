import 'package:enough_mail/enough_mail.dart';
import '../../../models/email_message.dart';
import '../../../models/attachment.dart';
import '../../../utils/url_extractor.dart';

/// Generic IMAP email client (Native Implementation)
class GenericImapService {
  GenericImapService._privateConstructor();
  static final GenericImapService instance = GenericImapService._privateConstructor();

  ImapClient? _client;
  bool _isConnected = false;
  String? _connectedProvider;

  // Common IMAP servers for quick lookup
  static const Map<String, Map<String, dynamic>> imapServers = {
    'yahoo': {'host': 'imap.mail.yahoo.com', 'port': 993, 'isSecure': true},
    'aol': {'host': 'imap.aol.com', 'port': 993, 'isSecure': true},
    'outlook': {'host': 'outlook.office365.com', 'port': 993, 'isSecure': true},
    // Add more as needed
  };

  /// Connect using Username/Password (or App Password)
  Future<bool> connectWithPassword({
    required String host,
    required int port,
    required bool isSecure,
    required String email,
    required String password,
  }) async {
    return _connectInternal(
      host: host,
      port: port,
      isSecure: isSecure,
      email: email,
      password: password,
      isOAuth: false, 
    );
  }

  Future<bool> _connectInternal({
    required String host,
    required int port,
    required bool isSecure,
    required String email,
    String? password,
    String? token,
    required bool isOAuth,
  }) async {
    try {
      // 1. Initialize Client
      _client = ImapClient(isLogEnabled: false);
      
      // 2. Connect
      // enough_mail's connectToServer automatically handles SSL/TLS if isSecure is true
      await _client!.connectToServer(host, port, isSecure: isSecure);
      
      // 3. Login
      if (isOAuth && token != null) {
        // OAuth logic (Placeholder - requires OauthAuthentication impl)
        throw UnimplementedError('OAuth not fully implemented. Use App Password.');
      } else if (password != null) {
         await _client!.login(email, password);
      } else {
        throw Exception('No credentials provided');
      }

      // 4. Select Inbox
      await _client!.selectInbox();

      _isConnected = true;
      _connectedProvider = host;
      return true;
    } catch (e) {
      if (_client != null && _client!.isConnected) {
        await _client!.logout();
      }
      _isConnected = false;
      _client = null;
      print('IMAP Connection Error: $e');
      rethrow;
    }
  }

  Future<void> disconnect() async {
    try {
      if (_client != null && _client!.isLoggedIn) {
        await _client!.logout();
      }
    } catch (e) {
      print('Error disconnecting: $e');
    } finally {
      _isConnected = false;
      _client = null;
      _connectedProvider = null;
    }
  }

  /// Fetch latest emails from Inbox
  Future<List<EmailMessage>> fetchInbox({int maxResults = 20}) async {
    if (!_isConnected || _client == null) {
      throw Exception('Not connected to IMAP server');
    }

    try {
      // Ensure we are in the INBOX
      await _client!.selectInbox();

      final status = _client!.mailbox;
      if (status == null || status.messagesExists == 0) {
        return [];
      }

      // Calculate range: Fetch specifically the last N messages
      // Message numbers are 1-based.
      final total = status.messagesExists;
      final start = total - maxResults + 1 > 0 ? total - maxResults + 1 : 1;
      final sequence = MessageSequence()..addRange(start, total);

      // Fetch headers + body structure + body parts (text)
      // We assume we want the full message content to parse links and body.
      final fetchResult = await _client!.fetchMessages(
        sequence, 
        'BODY.PEEK[]', // Fetch full body without marking as read
      );
      
      final messages = <EmailMessage>[];

      for (final mimeMessage in fetchResult.messages) {
        try {
          messages.add(_parseMimeMessage(mimeMessage));
        } catch (e) {
          print('Error parsing message: $e');
        }
      }

      // Return reversed (newest first)
      return messages.reversed.toList();
    } catch (e) {
      print('IMAP Fetch Error: $e');
      rethrow;
    }
  }

  EmailMessage _parseMimeMessage(MimeMessage mimeMsg) {
    // 1. Extract Body
    String? plainText = mimeMsg.decodeTextPlainPart();
    String? htmlText = mimeMsg.decodeTextHtmlPart();
    
    // Fallback if decode helpers fail but parts exist (rare edge cases)
    if (plainText == null && htmlText == null) {
       // Try simply getting the body if it's a simple text email
       if (mimeMsg.mediaType.type == 'text') {
         plainText = mimeMsg.decodeTextPlainPart(); // retry specifically
       }
    }
    
    final finalBody = plainText ?? htmlText ?? '(No Content)';
    
    // 2. Extract URLs
    // We prefer plain text for easier reliable extraction, but can scan HTML too
    final urls = UrlExtractor.extractUrls(finalBody);

    // 3. Extract Attachments
    final attachments = <Attachment>[];
    if (mimeMsg.hasAttachments()) {
      for (final part in mimeMsg.allParts) {
         final disposition = part.contentDisposition;
         final type = part.mediaType;
         
         // specific check for attachment disposition or non-text type
         if (disposition?.isAttachment == true || 
            (disposition?.isInline == false && type.type != 'text' && type.type != 'multipart')) {
             
             attachments.add(Attachment(
               id: 'imap_${DateTime.now().millisecondsSinceEpoch}_${attachments.length}',
               filename: part.decodeFileName() ?? 'unknown_file',
               mimeType: type.toString(),
               sizeBytes: part.body?.length ?? 0, // Note: This might be expensive if body is not loaded
             ));
         }
      }
    }

    return EmailMessage(
      id: mimeMsg.decodeMessageId() ?? 'imap_no_id_${DateTime.now().millisecondsSinceEpoch}',
      provider: _connectedProvider ?? 'imap',
      from: mimeMsg.fromEmail ?? 'unknown',
      fromName: mimeMsg.from?.fold('', (prev, addr) => addr.personalName ?? '') ?? 'Unknown Sender',
      subject: mimeMsg.decodeSubject() ?? '(No Subject)',
      bodyPlain: finalBody,
      bodyHtml: htmlText, // Can be null
      date: mimeMsg.decodeDate() ?? DateTime.now(),
      snippet: finalBody.replaceAll(RegExp(r'\s+'), ' ').trim().length > 100 
          ? '${finalBody.replaceAll(RegExp(r'\s+'), ' ').trim().substring(0, 100)}...' 
          : finalBody.replaceAll(RegExp(r'\s+'), ' ').trim(),
      urls: urls,
      attachments: attachments,
    );
  }

  bool isConnected() => _isConnected;
}
