import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../models/email_message.dart';
import '../hazard_api_service.dart';
import '../inbox_api_service.dart';
import '../notification/local_notification_service.dart';
import '../settings/app_settings_service.dart';

/// Mail provider enum (top-level because Dart doesn't allow nested enums)
enum MailProvider { mailhook }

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

  final MailProvider _currentProvider = MailProvider.mailhook;
  final String _userEmail = 'mailhook-user';
  List<EmailMessage> _inboxEmails = [];
  final Set<String> _knownEmailIds = <String>{};
  Timer? _watchTimer;
  final bool _isSyncing = false;
  String _syncStatus = 'Not syncing';
  StreamController<List<EmailMessage>>? _emailStreamController;

  final InboxApiService _inboxApi = InboxApiService();
  final HazardApiService _hazardApi = HazardApiService();

  /// Mailhook-only provider mode
  Future<MailProvider> detectProvider() async => MailProvider.mailhook;

  /// Get stream of inbox emails for UI subscription
  Stream<List<EmailMessage>> getInboxStream() {
    _emailStreamController ??= StreamController<List<EmailMessage>>.broadcast();
    return _emailStreamController!.stream;
  }

  /// Fetch latest emails from authenticated provider
  Future<void> fetchInbox({int maxResults = 20}) async {
    try {
      _setSyncStatus('Fetching emails...');
      final rawEmails = await _fetchFromMailhook(maxResults);
      final existingById = {for (final e in _inboxEmails) e.id: e};
      final newEmails = <EmailMessage>[];
      final merged = <EmailMessage>[];

      for (final email in rawEmails) {
        final cached = existingById[email.id];
        if (cached != null) {
          merged.add(cached);
        } else {
          newEmails.add(email);
        }
      }

      merged.addAll(newEmails);
      merged.sort((a, b) => b.date.compareTo(a.date));
      _inboxEmails = merged;
      _setSyncStatus('Inbox synced');
      await _notifyForNewEmails(newEmails);
      notifyListeners();
      _emailStreamController?.add(_inboxEmails);
    } catch (e) {
      _setSyncStatus('Error: $e');
      if (kDebugMode) print('Fetch inbox error: $e');
    }
  }

  Future<List<EmailMessage>> _fetchFromMailhook(int maxResults) async {
    final safe = await _inboxApi.getInbox();
    final hazard = await _hazardApi.getHazardEmails();
    final all = <Map<String, dynamic>>[...safe, ...hazard];

    final mapped = all
        .map(_emailFromApi)
        .where((e) => e.id.isNotEmpty)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    if (mapped.length > maxResults) {
      return mapped.take(maxResults).toList();
    }
    return mapped;
  }

  EmailMessage _emailFromApi(Map<String, dynamic> map) {
    final id = (map['id'] ?? '').toString();
    final body = (map['body'] ?? '').toString();
    final sender = (map['sender'] ?? 'Unknown').toString();
    final subject = (map['subject'] ?? '(No Subject)').toString();
    final timestamp = DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now();
    final riskScore = (map['risk_score'] as num?)?.toDouble() ?? 0;

    ScanStatus status = ScanStatus.safe;
    if (riskScore >= 70) {
      status = ScanStatus.dangerous;
    } else if (riskScore >= 40) {
      status = ScanStatus.suspicious;
    }

    final snippet = body.length > 120 ? '${body.substring(0, 120)}...' : body;
    return EmailMessage(
      id: id,
      provider: 'mailhook',
      from: sender,
      subject: subject,
      bodyPlain: body,
      date: timestamp,
      snippet: snippet,
      urls: const [],
      attachments: const [],
      scanStatus: status,
      phishingConfidence: riskScore / 100.0,
      scanReasoning: (map['explanation'] ?? '').toString(),
    );
  }

  /// Watch for new emails from provider
  Future<void> watchForNewEmails() async {
    _watchTimer?.cancel();
    _setSyncStatus('Live sync started');
    _watchTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      fetchInbox(maxResults: 30);
    });
  }

  /// Stop watching for new emails
  Future<void> stopWatching() async {
    _watchTimer?.cancel();
    _watchTimer = null;
    _setSyncStatus('Live sync stopped');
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

  Future<void> _notifyForNewEmails(List<EmailMessage> emails) async {
    if (!await AppSettingsService.notificationsEnabled()) return;
    final persistedIds = await AppSettingsService.getKnownMailIds();
    _knownEmailIds.addAll(persistedIds);

    for (final email in emails) {
      final isNew = _knownEmailIds.add(email.id);
      if (!isNew) continue;

      final payload = jsonEncode({
        'id': email.id,
        'subject': email.subject,
        'sender': email.from,
        'body': email.bodyPlain,
        'riskLevel': email.scanStatus == ScanStatus.dangerous || email.scanStatus == ScanStatus.suspicious ? 'phishing' : 'safe',
        'confidence': email.phishingConfidence,
        'timestamp': email.date.toIso8601String(),
        'snippet': email.snippet,
      });

      await LocalNotificationService.instance.showNewMailNotification(
        sender: ((email.fromName ?? '').trim().isNotEmpty ? email.fromName! : email.from),
        subject: email.subject,
        isRisky: email.scanStatus == ScanStatus.dangerous || email.scanStatus == ScanStatus.suspicious,
        payload: payload,
      );
    }
    await AppSettingsService.saveKnownMailIds(_knownEmailIds);
  }

  @override
  void dispose() {
    _watchTimer?.cancel();
    _emailStreamController?.close();
    super.dispose();
  }
}
