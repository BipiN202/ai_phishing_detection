import '../../../models/email_message.dart';

/// Generic IMAP email client (Web/Mock Implementation)
class GenericImapService {
  GenericImapService._privateConstructor();
  static final GenericImapService instance = GenericImapService._privateConstructor();

  static const Map<String, Map<String, dynamic>> imapServers = {
    'yahoo': {'host': 'imap.mail.yahoo.com', 'port': 993, 'isSecure': true},
    'aol': {'host': 'imap.aol.com', 'port': 993, 'isSecure': true},
    'outlook': {'host': 'outlook.office365.com', 'port': 993, 'isSecure': true},
  };

  bool _isConnected = false;

  Future<bool> connect(String provider, String email, String accessToken) async {
    // Mock connection
    await Future.delayed(const Duration(seconds: 1));
    _isConnected = true;
    return true;
  }

  Future<bool> connectWithPassword({
    required String host,
    required int port,
    required bool isSecure,
    required String email,
    required String password,
  }) async {
    // Mock connection
    await Future.delayed(const Duration(seconds: 1));
    _isConnected = true;
    return true;
  }

  Future<void> disconnect() async {
    _isConnected = false;
  }

  Future<List<EmailMessage>> fetchInbox({int maxResults = 20}) async {
    if (!_isConnected) throw Exception('Not connected');
    
    // Return fake emails on Web
    return [
      EmailMessage(
        id: 'web_mock_1',
        provider: 'imap_mock',
        from: 'security@bank-verify.com',
        fromName: 'Bank Security',
        subject: 'URGENT: Verify your account',
        bodyPlain: 'Please click here to verify your account immediately. http://shady-link.com',
        date: DateTime.now(),
        snippet: 'Please click here to verify...',
        urls: ['http://shady-link.com'],
        attachments: [],
      ),
      EmailMessage(
        id: 'web_mock_2',
        provider: 'imap_mock',
        from: 'friend@example.com',
        fromName: 'Friendly User',
        subject: 'Lunch tomorrow?',
        bodyPlain: 'Hey, do you want to grab lunch?',
        date: DateTime.now().subtract(const Duration(minutes: 5)),
        snippet: 'Hey, do you want to grab lunch?',
        urls: [],
        attachments: [],
      ),
    ];
  }

  bool isConnected() => _isConnected;
}
