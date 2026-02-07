import '../../models/email_message.dart';
import 'generic_imap_service.dart';

/// Yahoo Mail specific IMAP service
/// 
/// Yahoo Mail uses standard IMAP with XOAUTH2 authentication.
/// This service wraps GenericImapService with Yahoo-specific configuration.
class YahooImapService {
  YahooImapService._privateConstructor();
  static final YahooImapService instance = YahooImapService._privateConstructor();

  final GenericImapService _imapService = GenericImapService.instance;

  /// Yahoo Mail IMAP server configuration
  static const String yahooImapHost = 'imap.mail.yahoo.com';
  static const int yahooImapPort = 993;

  /// Connect to Yahoo Mail via IMAP
  Future<bool> connect(String yahooEmail, String accessToken) async {
    try {
      return await _imapService.connect('yahoo', yahooEmail, accessToken);
    } catch (e) {
      rethrow;
    }
  }

  /// Fetch latest emails from Yahoo inbox
  Future<List<EmailMessage>> fetchInbox({int maxResults = 20}) async {
    try {
      final uids = await _imapService.fetchInboxUIDs(maxResults: maxResults);
      final messages = await _imapService.fetchMessages(uids);
      return messages;
    } catch (e) {
      rethrow;
    }
  }

  /// Disconnect from Yahoo Mail
  Future<void> disconnect() async {
    try {
      await _imapService.disconnect();
    } catch (e) {
      rethrow;
    }
  }

  /// Start listening for new emails via IDLE
  /// 
  /// Yahoo Mail supports the IDLE extension (RFC 2177)
  /// which allows the server to push new email notifications
  Future<void> startIdle() async {
    try {
      await _imapService.startIdle();
    } catch (e) {
      rethrow;
    }
  }

  /// Stop IDLE listening
  Future<void> stopIdle() async {
    try {
      await _imapService.stopIdle();
    } catch (e) {
      rethrow;
    }
  }

  /// Check if connected
  bool isConnected() => _imapService.isConnected();
}
