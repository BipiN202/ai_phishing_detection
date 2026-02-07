import 'dart:async';
import 'dart:math';
import '../../models/email_message.dart';
import '../../utils/url_extractor.dart'; // Assuming this exists from previous steps

/// Service responsible for securely ingesting emails into the application.
/// 
/// **Privacy & Security Constraints:**
/// 1. No direct background surveillance of user's personal inbox.
/// 2. Ingestion is strictly user-initiated (e.g., via forwarding).
/// 3. Data is fetched only from the designated forwarding target (simulated).
/// 4. Minimal data extraction (Sender, Subject, Body, URLs).
/// 
/// **Phase 1 Implementation:**
/// - Simulates a forwarding mechanism.
/// - Generates a unique forwarding address.
/// - Fetches "forwarded" emails from a mock source.
class EmailIngestionService {
  // Private constructor for Singleton pattern
  EmailIngestionService._privateConstructor();
  static final EmailIngestionService instance = EmailIngestionService._privateConstructor();

  /// The domain used for the forwarding service.
  /// In a real implementation, this would be a secure inbound mail server.
  static const String _forwardingDomain = 'scan.local.app';

  /// Generates a unique forwarding email address for the user.
  /// 
  /// **Design Decision:** 
  /// Using a unique alias per user/session allows for:
  /// - Isolation of user data.
  /// - Rate limiting per user.
  /// - Easy revocation of the address.
  String generateForwardingAddress({String? userId}) {
    // For Phase 1 (Local/Mock), we return a static format or simple random.
    // In production, this would be cryptographically generated and mapped to the user.
    final alias = userId != null 
        ? 'user.${userId.substring(0, 8)}' 
        : 'user.${Random().nextInt(99999).toString().padLeft(5, '0')}';
    
    return '$alias@$_forwardingDomain';
  }

  /// Fetches emails that have been forwarded to the ingestion address.
  /// 
  /// **Privacy Note:**
  /// This function simulates an authenticated fetch from the ingestion server.
  /// It does NOT access the user's personal email accounts (Gmail/Outlook).
  Future<List<EmailMessage>> fetchForwardedEmails() async {
    // Simulate network delay
    await Future.delayed(const Duration(seconds: 1));

    // MOCK DATA: Simulate finding 2 forwarded suspicious emails
    // In production, this would make a secure HTTPS call to the ingestion API.
    return [
      _createMockEmail(
        id: 'ingest_001',
        from: 'alerts@b4nk-security-update.com',
        subject: 'FWD: Action Required: Unusual Login Attempt',
        body: '''
---------- Forwarded message ----------
From: Bank Security <alerts@b4nk-security-update.com>
Date: Wed, Jan 29, 2026 at 10:30 AM
Subject: Action Required: Unusual Login Attempt
To: User <user@example.com>

We detected a login from an unknown device.
Please click here to verify your identity: http://secure-b4nk.com/login

If this was you, ignore this message.
        ''',
      ),
      _createMockEmail(
        id: 'ingest_002',
        from: 'lottery-winner@lucky-prize.net',
        subject: 'FWD: CONGRATULATIONS! You won!',
        body: '''
---------- Forwarded message ----------
From: Prize Dept <lottery-winner@lucky-prize.net>
Date: Wed, Jan 29, 2026 at 09:15 AM
Subject: CONGRATULATIONS! You won!
To: User <user@example.com>

You have been selected for the grand prize of \$1,000,000!
Claim now: http://bit.ly/claim-prize-now
        ''',
      ),
    ];
  }

  /// Helper to create and normalize a mock email.
  /// 
  /// **Normalization Logic:**
  /// - Strips HTML (simulated by using plain text input).
  /// - Extracts URLs.
  /// - Sets provider to 'ingestion' to verify source.
  EmailMessage _createMockEmail({
    required String id,
    required String from,
    required String subject,
    required String body,
  }) {
    // 1. URL Extraction
    // Using a simple regex or the project's UrlExtractor if available.
    // Here we simulate extraction for the mock.
    final urls = _extractUrls(body);

    return EmailMessage(
      id: id,
      provider: 'ingestion', // Explicitly marking as ingested
      from: from,
      subject: subject,
      bodyPlain: body,
      snippet: body.length > 100 ? body.substring(0, 100) : body,
      date: DateTime.now(),
      urls: urls,
      scanStatus: ScanStatus.unscanned, // Ready for local AI scan
    );
  }

  List<String> _extractUrls(String text) {
    // Basic regex for demonstration (Production should use robust parsing)
    final RegExp urlRegExp = RegExp(
      r'((https?:www\.)|(https?:\/\/)|(www\.))[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9]{1,6}(\/[-a-zA-Z0-9()@:%_\+.~#?&\/\/=]*)?'
    );
    final matches = urlRegExp.allMatches(text);
    return matches.map((m) => m.group(0) ?? '').where((u) => u.isNotEmpty).toList();
  }
}
