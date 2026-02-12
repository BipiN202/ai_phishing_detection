import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../database/local_db.dart';
import '../../models/email_message.dart';
import '../auth/google_auth_service.dart';
import '../auth/microsoft_auth_service.dart';
import '../auth/generic_imap_auth_service.dart';
import '../mail/gmail_api_service.dart';
import 'generic_imap_service.dart';
import '../security/phishing_scanner_service.dart';

/// Mail provider enum (top-level because Dart doesn't allow nested enums)
enum MailProvider {
  gmail,
  outlook,
  yahoo,
  other,
  unknown,
}

/// Unified mail manager orchestrating all email access
/// 
/// This is the CRITICAL service that:
/// 1. Detects which provider user authenticated with
/// 2. Routes requests to correct provider service
/// 3. Fetches emails from that provider
/// 4. Normalizes to unified EmailMessage model
/// 5. Scans each email for phishing
/// 6. Stores results in local database
/// 7. Notifies UI via streams
class MailUnifiedManager extends ChangeNotifier {
  MailUnifiedManager._privateConstructor();
  static final MailUnifiedManager instance = MailUnifiedManager._privateConstructor();

  late MailProvider _currentProvider;
  String? _userEmail;
  List<EmailMessage> _inboxEmails = [];
  final bool _isSyncing = false;
  String _syncStatus = 'Not syncing';
  StreamController<List<EmailMessage>>? _emailStreamController;

  final GoogleAuthService _googleAuth = GoogleAuthService.instance;
  final MicrosoftAuthService _microsoftAuth = MicrosoftAuthService.instance;
  final GenericImapAuthService _imapAuth = GenericImapAuthService.instance;
  final GmailApiService _gmailService = GmailApiService.instance;
  final PhishingScannerService _scanner = PhishingScannerService.instance;

  /// Detect authenticated provider
  Future<MailProvider> detectProvider() async {
    // if (await _googleAuth.isSignedIn()) {
    //   _currentProvider = MailProvider.gmail;
    //   _userEmail = await _googleAuth.getUserEmail();
    //   return MailProvider.gmail;
    // }

    // Check for demo/mock mode
    if (await _googleAuth.isSignedIn()) {
       // We use GoogleAuthService to store the mock flag
       _currentProvider = MailProvider.gmail;
       _userEmail = "demo.user@example.com";
       return MailProvider.gmail;
    }

    if (await _microsoftAuth.isSignedIn()) {
      _currentProvider = MailProvider.outlook;
      _userEmail = await _microsoftAuth.getUserEmail();
      return MailProvider.outlook;
    }

    if (await _imapAuth.isAuthenticated()) {
      final provider = _imapAuth.getProvider();
      if (provider == 'yahoo') {
        _currentProvider = MailProvider.yahoo;
      } else if (provider == 'outlook') {
        _currentProvider = MailProvider.outlook;
      } else {
        _currentProvider = MailProvider.other;
      }
      _userEmail = _imapAuth.getUserEmail();
      return _currentProvider;
    }

    _currentProvider = MailProvider.unknown;
    return MailProvider.unknown;
  }

  /// Get stream of inbox emails for UI subscription
  Stream<List<EmailMessage>> getInboxStream() {
    _emailStreamController ??= StreamController<List<EmailMessage>>.broadcast();
    return _emailStreamController!.stream;
  }

  /// Fetch latest emails from authenticated provider
  Future<void> fetchInbox({int maxResults = 20}) async {
    try {
      _setSyncStatus('Fetching emails...');

      final provider = await detectProvider();
      if (provider == MailProvider.unknown) {
        _setSyncStatus('No provider authenticated');
        return;
      }

      final rawEmails = await _fetchEmailsFromProvider(maxResults);
      
      _setSyncStatus('Scanning for phishing...');
      final scannedEmails = await _scanEmails(rawEmails);
      
      _inboxEmails = scannedEmails;
      _setSyncStatus('Inbox synced');
      
      notifyListeners();
      _emailStreamController?.add(_inboxEmails);
    } catch (e) {
      _setSyncStatus('Error: $e');
      if (kDebugMode) print('Fetch inbox error: $e');
    }
  }

  /// Fetch emails from appropriate provider
  Future<List<EmailMessage>> _fetchEmailsFromProvider(int maxResults) async {
    switch (_currentProvider) {
      case MailProvider.gmail:
        return await _fetchFromGmail(maxResults);
        // return []; // Gmail disabled for demo
      case MailProvider.outlook:
        return await _fetchFromOutlook(maxResults);
      case MailProvider.yahoo:
      case MailProvider.other:
        return await _fetchFromImap(maxResults);
      case MailProvider.unknown:
        return [];
    }
  }

  /// Generate Mock Data for Demo Mode
  Future<List<EmailMessage>> _fetchFromGmail(int maxResults) async {
    // Return hardcoded demo data
    
    // 1. Phishing Email
    final phishing = EmailMessage(
      id: 'demo_phishing_1',
      provider: 'demo',
      from: 'security@paypaI-support.com', // Typo in domain
      fromName: 'PayPal Security',
      subject: 'URGENT: Unusual Activity on your account',
      bodyPlain: 'We noticed unusual activity. Please verify your identity immediately to avoid account suspension. Click here: http://bit.ly/verify-paypal',
      date: DateTime.now().subtract(const Duration(minutes: 10)),
      snippet: 'We noticed unusual activity. Please verify your identity...',
      urls: ['http://bit.ly/verify-paypal'],
      attachments: [],
    );

    // 2. Safe Email
    final safe = EmailMessage(
      id: 'demo_safe_1',
      provider: 'demo',
      from: 'newsletter@techcrunch.com',
      fromName: 'TechCrunch',
      subject: 'Daily News: AI Startups booming',
      bodyPlain: 'Here is your daily digest of tech news. Read more on our website.',
      date: DateTime.now().subtract(const Duration(hours: 2)),
      snippet: 'Here is your daily digest of tech news...',
      urls: ['https://techcrunch.com'],
      attachments: [],
    );
    
    // 3. Suspicious Email
    final suspicious = EmailMessage(
      id: 'demo_suspicious_1',
      provider: 'demo',
      from: 'ceo@company-internal.net',
      fromName: 'CEO Office',
      subject: 'Wire Transfer Request',
      bodyPlain: 'Can you process this wire transfer quickly? I am in a meeting.',
      date: DateTime.now().subtract(const Duration(days: 1)),
      snippet: 'Can you process this wire transfer quickly?',
      urls: [],
      attachments: [],
    );

    return [phishing, safe, suspicious];
  }

  /// Fetch from Microsoft Graph (stub)
  Future<List<EmailMessage>> _fetchFromOutlook(int maxResults) async {
    // For demo, we use the Generic IMAP implementation for Outlook as well
    return _fetchFromImap(maxResults);
  }

  /// Fetch from generic IMAP
  Future<List<EmailMessage>> _fetchFromImap(int maxResults) async {
    try {
      final imapService = GenericImapService.instance;
      
      // Get credentials
      final provider = _imapAuth.getProvider();
      final email = _imapAuth.getUserEmail();
      final password = await _imapAuth.getPassword();
      
      if (provider == null || email == null || password == null) {
          if (kDebugMode) print('Missing IMAP credentials');
          return [];
      }
      
      // Connect if not already connected
      if (!imapService.isConnected()) {
        final config = GenericImapService.imapServers[provider];
        if (config == null) return [];
        
        await imapService.connectWithPassword(
            host: config['host'],
            port: config['port'],
            isSecure: config['isSecure'],
            email: email,
            password: password,
        );
      }
      
      return await imapService.fetchInbox(maxResults: maxResults);
    } catch (e) {
      if (kDebugMode) print('IMAP fetch error: $e');
      return [];
    }
  }

  /// Scan emails for phishing
  Future<List<EmailMessage>> _scanEmails(List<EmailMessage> emails) async {
    final scanned = <EmailMessage>[];

    for (int i = 0; i < emails.length; i++) {
      _setSyncStatus('Scanning email ${i + 1}/${emails.length}...');

      try {
        final scanResult = await _scanner.scanEmail(emails[i]);
        
        // Update email with scan results
        emails[i].phishingConfidence = scanResult.confidence;
        emails[i].suspiciousIndicators = scanResult.suspiciousIndicators;
        emails[i].scanReasoning = scanResult.reasoning;
        
        if (scanResult.isPhishing) {
          emails[i].scanStatus = ScanStatus.dangerous;
        } else if (scanResult.confidence > 0.3 || scanResult.suspiciousIndicators.isNotEmpty) {
          emails[i].scanStatus = ScanStatus.suspicious;
        } else {
          emails[i].scanStatus = ScanStatus.safe;
        }
        
        // Save to Local DB so UI can pick it up
        await LocalDB.instance.saveScan(emails[i], scanResult);
        
        scanned.add(emails[i]);
      } catch (e) {
        if (kDebugMode) print('Scan error for ${emails[i].id}: $e');
        // On error, mark as unscanned or keep existing
        scanned.add(emails[i]);
      }
    }

    return scanned;
  }

  /// DEMO: Simulate an incoming email
  Future<void> simulateIncomingEmail({bool isPhishing = true}) async {
    _setSyncStatus('Simulating incoming mail...');
    
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final EmailMessage demoEmail;
    
    if (isPhishing) {
      demoEmail = EmailMessage(
        id: 'demo_sim_$id',
        provider: 'demo',
        from: 'security@net-flix-verify.com',
        fromName: 'Netflix Support',
        subject: 'Your account is on hold',
        bodyPlain: 'We were unable to process your payment. Please update your payment details immediately to continue watching.',
        date: DateTime.now(),
        snippet: 'We were unable to process your payment...',
        urls: ['http://bit.ly/netflix-secure-update'],
        attachments: [],
      );
    } else {
      demoEmail = EmailMessage(
        id: 'demo_sim_$id',
        provider: 'demo',
        from: 'notifications@github.com',
        fromName: 'GitHub',
        subject: 'You have been added to a team',
        bodyPlain: 'You have been added to the "Developers" team in the @acme-corp organization.',
        date: DateTime.now(),
        snippet: 'You have been added to the "Developers" team...',
        urls: ['https://github.com/orgs/acme-corp/teams/developers'],
        attachments: [],
      );
    }

    // Add to list immediately
    _inboxEmails.insert(0, demoEmail);
    notifyListeners();
    _emailStreamController?.add(_inboxEmails);

    // Scan and Save asynchronously
    final scanResult = await _scanner.scanEmail(demoEmail);
    
    demoEmail.phishingConfidence = scanResult.confidence;
    demoEmail.scanReasoning = scanResult.reasoning;
    demoEmail.suspiciousIndicators = scanResult.suspiciousIndicators;
    
    if (scanResult.isPhishing) {
      demoEmail.scanStatus = ScanStatus.dangerous;
    } else {
      demoEmail.scanStatus = ScanStatus.safe;
    }

    await LocalDB.instance.saveScan(demoEmail, scanResult);
    
    _setSyncStatus('New email received');
    notifyListeners();
    _emailStreamController?.add(_inboxEmails);
  }

  /// Watch for new emails from provider
  Future<void> watchForNewEmails() async {
    // TODO: Implement provider-specific watchers
    // Gmail: use watch() with Pub/Sub
    // Outlook: use delta query or webhook
    // IMAP: use IDLE mode
  }

  /// Stop watching for new emails
  Future<void> stopWatching() async {
    // TODO: Implement stop logic
  }

  /// Get current inbox emails
  List<EmailMessage> getInboxEmails() => _inboxEmails;

  /// Get sync status
  String getSyncStatus() => _syncStatus;

  /// Check if currently syncing
  bool isSyncing() => _isSyncing;

  /// Get current provider
  MailProvider getCurrentProvider() => _currentProvider;

  /// Get user email
  String? getUserEmail() => _userEmail;

  void _setSyncStatus(String status) {
    _syncStatus = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _emailStreamController?.close();
    super.dispose();
  }
}
