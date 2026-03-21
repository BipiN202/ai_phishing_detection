import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/models/scan_result.dart';
import '../../models/email_message.dart';
import '../security/phishing_scanner_service.dart' as local_scan;

class EmailRetestService {
  EmailRetestService._privateConstructor();
  static final EmailRetestService instance = EmailRetestService._privateConstructor();

  Future<ScanResult> retestEmail(ScanResult email) async {
    // On web, prefer local retest to avoid noisy 404s when local backend
    // does not expose /api/retest-email.
    if (kIsWeb) {
      return _localRetest(email);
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

        return _toScanResult(
          base: email,
          riskScore: riskScore,
          explanation: explanation,
          urls: urls,
          id: (json['id'] as String?) ?? email.id,
        );
      }

      // If backend hasn't been updated yet (404/501), fall back to local scanner
      if (response.statusCode == 404 || response.statusCode == 501) {
        return _localRetest(email);
      }

      throw Exception('Retest failed: ${response.statusCode}');
    } catch (_) {
      // Network/server unavailable: still allow in-app retest.
      return _localRetest(email);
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
