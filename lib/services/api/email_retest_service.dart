import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/models/scan_result.dart';
import '../../database/local_db.dart';
import '../../models/email_message.dart';
import '../mail/mail_unified_manager.dart';
import '../security/phishing_scanner_service.dart' as local_scan;

/// Result of [EmailRetestService.retestEmail] including optional safe-mailbox migration info.
class EmailRetestOutcome {
  const EmailRetestOutcome({
    required this.result,
    this.safeMigration,
  });

  final ScanResult result;

  /// Non-null when retest cleared the threat (server SAFE and/or local low-risk) and migration was considered.
  final SafeMigrationNotice? safeMigration;
}

/// Whether the app could move this message to Safe mail on the server and refresh lists.
class SafeMigrationNotice {
  const SafeMigrationNotice({required this.syncedToServer});

  /// Local lists refreshed and server stores this email as SAFE (or server already was SAFE).
  final bool syncedToServer;
}

class EmailRetestService {
  EmailRetestService._privateConstructor();
  static final EmailRetestService instance = EmailRetestService._privateConstructor();

  Future<EmailRetestOutcome> retestEmail(ScanResult email) async {
    // On web, prefer local retest to avoid noisy 404s when local backend
    // does not expose /api/retest-email.
    if (kIsWeb) {
      final result = await _localRetest(email);
      final migration = await _applySafeRetestSideEffects(
        emailId: email.id,
        result: result,
        serverRetestReturnedSafe: false,
      );
      return EmailRetestOutcome(result: result, safeMigration: migration);
    }

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/retest-email'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'id': email.id,
          'sender': email.sender,
          'subject': email.subject,
          'body': email.body,
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final riskScore = (json['risk_score'] as num?)?.toDouble() ?? (email.confidence * 100);
        final explanation = (json['explanation'] as String?) ?? '';
        final urls = (json['urls'] is List)
            ? (json['urls'] as List).map((e) => e.toString()).toList()
            : email.suspiciousPhrases;
        final statusStr = (json['status'] as String?) ?? '';
        final serverSafe = statusStr.toUpperCase() == 'SAFE';

        final result = _toScanResult(
          base: email,
          riskScore: riskScore,
          explanation: explanation,
          urls: urls,
          id: (json['id'] as String?) ?? email.id,
        );
        final migration = await _applySafeRetestSideEffects(
          emailId: email.id,
          result: result,
          serverRetestReturnedSafe: serverSafe,
        );
        return EmailRetestOutcome(result: result, safeMigration: migration);
      }

      // If backend hasn't been updated yet (404/501), fall back to local scanner
      if (response.statusCode == 404 || response.statusCode == 501) {
        final result = await _localRetest(email);
        final migration = await _applySafeRetestSideEffects(
          emailId: email.id,
          result: result,
          serverRetestReturnedSafe: false,
        );
        return EmailRetestOutcome(result: result, safeMigration: migration);
      }

      throw Exception('Retest failed: ${response.statusCode}');
    } catch (_) {
      // Network/server unavailable: still allow in-app retest.
      final result = await _localRetest(email);
      final migration = await _applySafeRetestSideEffects(
        emailId: email.id,
        result: result,
        serverRetestReturnedSafe: false,
      );
      return EmailRetestOutcome(result: result, safeMigration: migration);
    }
  }

  /// When retest shows no threat: persist SAFE on server if needed, drop local hazard row, refresh mail lists.
  /// Returns a notice for UI when the “no threat” path was taken; null if still treated as a threat or no id.
  Future<SafeMigrationNotice?> _applySafeRetestSideEffects({
    required String emailId,
    required ScanResult result,
    required bool serverRetestReturnedSafe,
  }) async {
    if (emailId.isEmpty) return null;
    final noThreat = serverRetestReturnedSafe || result.isSafe;
    if (!noThreat) return null;

    if (!serverRetestReturnedSafe) {
      final ok = await _postMigrateEmailToSafe(
        id: emailId,
        riskScore: result.confidence * 100,
        explanation: result.riskFactors.isNotEmpty ? result.riskFactors.first : '',
      );
      if (!ok) {
        return const SafeMigrationNotice(syncedToServer: false);
      }
    }

    await LocalDB.instance.deleteScanById(emailId);
    await MailUnifiedManager.instance.fetchInbox(maxResults: 30);
    return const SafeMigrationNotice(syncedToServer: true);
  }

  Future<bool> _postMigrateEmailToSafe({
    required String id,
    required double riskScore,
    required String explanation,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/migrate-email-to-safe'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'id': id,
              'risk_score': riskScore,
              'explanation': explanation,
            }),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<ScanResult> _localRetest(ScanResult email) async {
    final msg = EmailMessage(
      id: email.id,
      provider: 'mailhook',
      from: email.sender,
      subject: email.subject,
      bodyPlain: email.body,
      bodyHtml: '',
      date: email.timestamp,
      snippet: email.snippet.isNotEmpty ? email.snippet : email.body,
      urls: _extractUrls(email.body),
    );

    final local = await local_scan.PhishingScannerService.instance.scanEmail(msg);
    final riskScore = local.confidence * 100.0;
    return _toScanResult(
      base: email,
      riskScore: riskScore,
      explanation: local.reasoning,
      urls: _extractUrls(email.body),
      id: email.id,
    );
  }

  ScanResult _toScanResult({
    required ScanResult base,
    required double riskScore,
    required String explanation,
    required List<String> urls,
    required String id,
  }) {
    RiskLevel level;
    if (riskScore >= 70) {
      level = RiskLevel.phishing;
    } else if (riskScore >= 40) {
      level = RiskLevel.suspicious;
    } else {
      level = RiskLevel.safe;
    }

    return ScanResult(
      id: id,
      subject: base.subject,
      body: base.body,
      sender: base.sender,
      riskLevel: level,
      confidence: (riskScore.clamp(0, 100)) / 100.0,
      riskFactors: explanation.isNotEmpty ? [explanation] : base.riskFactors,
      suspiciousPhrases: urls,
      timestamp: DateTime.now(),
      snippet: base.snippet,
    );
  }

  List<String> _extractUrls(String text) {
    final exp = RegExp(r'https?://[\w/\.\-\?\=&%#]+', caseSensitive: false);
    return exp.allMatches(text).map((m) => m.group(0)!).toList();
  }
}
