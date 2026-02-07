import '../../models/email_message.dart';
import 'phishing_scanner_service.dart';

/// Explainability service for phishing predictions
/// 
/// Generates human-readable explanations for why an email
/// was flagged as suspicious/phishing. This helps users understand
/// and trust the AI detection system.
class ExplainabilityService {
  ExplainabilityService._privateConstructor();
  static final ExplainabilityService instance = ExplainabilityService._privateConstructor();

  /// Generate explanation for email scan result
  /// 
  /// Returns a user-friendly explanation of suspicious indicators
  /// and why the email was flagged
  String explainScanResult(
    EmailMessage email,
    ScanResult scanResult,
  ) {
    if (!scanResult.isPhishing) {
      return 'This email appears safe. No phishing indicators detected.';
    }

    final reasons = <String>[];

    if (scanResult.suspiciousIndicators.contains('suspicious_keywords')) {
      reasons.add('• Contains phishing keywords like "verify account", "confirm password", or "update credentials"');
    }

    if (scanResult.suspiciousIndicators.contains('url_domain_mismatch')) {
      reasons.add('• Contains links from domains different from sender\'s domain (domain spoofing)');
    }

    if (scanResult.suspiciousIndicators.contains('short_urls_or_untrusted_domains')) {
      reasons.add('• Contains shortened URLs or URLs from untrusted domains (.tk, .ml, .ga)');
    }

    if (scanResult.suspiciousIndicators.contains('urgent_action_required')) {
      reasons.add('• Message uses urgency tactics ("Act now!", "Immediate action required")');
    }

    if (scanResult.suspiciousIndicators.contains('grammar_spelling_errors')) {
      reasons.add('• Contains multiple grammar or spelling errors typical of phishing');
    }

    if (scanResult.suspiciousIndicators.contains('suspicious_attachments')) {
      reasons.add('• Contains potentially dangerous file attachments (.exe, .scr, .zip with executables)');
    }

    if (scanResult.suspiciousIndicators.contains('sender_domain_spoofing')) {
      reasons.add('• Sender domain doesn\'t match sender email address');
    }

    return '''
PHISHING WARNING - This email is likely fraudulent

Risk Level: ${_getRiskLevel(scanResult.confidence)}
Confidence: ${(scanResult.confidence * 100).toStringAsFixed(0)}%

Suspicious Indicators:
${reasons.join('\n')}

${_getSafetyTips()}''';
  }

  /// Get risk level label
  String _getRiskLevel(double confidence) {
    if (confidence >= 0.9) return 'CRITICAL';
    if (confidence >= 0.7) return 'HIGH';
    if (confidence >= 0.5) return 'MEDIUM';
    return 'LOW';
  }

  /// Get safety tips
  String _getSafetyTips() {
    return '''Safety Tips:
✓ Never click links in suspicious emails
✓ Never reply with personal or financial information
✓ Verify by contacting the organization directly
✓ Report phishing to the email provider
✓ Delete the email after reporting

This email has been scanned on-device using machine learning.
No data was uploaded to any server.''';
  }

  /// Generate confidence explanation
  /// 
  /// Explains what the confidence score means
  String explainConfidence(double confidence) {
    final percent = (confidence * 100).toStringAsFixed(0);

    if (confidence >= 0.9) {
      return 'CRITICAL ($percent%): This email is almost certainly phishing. Delete immediately.';
    }

    if (confidence >= 0.7) {
      return 'HIGH ($percent%): This email shows strong indicators of phishing. Exercise caution.';
    }

    if (confidence >= 0.5) {
      return 'MEDIUM ($percent%): This email has some phishing indicators. Be cautious with links.';
    }

    if (confidence >= 0.3) {
      return 'LOW ($percent%): This email has minor suspicious indicators. Likely safe but be aware.';
    }

    return 'SAFE ($percent%): This email appears to be legitimate.';
  }

  /// Generate summary explanation (short form)
  String generateSummary(ScanResult scanResult) {
    if (!scanResult.isPhishing) {
      return 'Appears safe';
    }

    final count = scanResult.suspiciousIndicators.length;
    final confidence = (scanResult.confidence * 100).toStringAsFixed(0);
    return 'Phishing risk ($confidence%) - $count warning signs';
  }

  /// Highlight suspicious parts of email for UI
  /// 
  /// Returns structured data for UI to highlight suspicious content
  Map<String, dynamic> generateHighlights(EmailMessage email, ScanResult scanResult) {
    return {
      'subject': _highlightIfSuspicious(email.subject, scanResult),
      'sender': _highlightSender(email.from, email.subject, scanResult),
      'body_snippets': _highlightBodySnippets(email.bodyPlain, scanResult),
      'urls': _highlightUrls(email.urls, scanResult),
      'overall_risk': _getRiskLevel(scanResult.confidence),
    };
  }

  String _highlightIfSuspicious(String text, ScanResult scanResult) {
    if (scanResult.suspiciousIndicators.contains('suspicious_keywords')) {
      return '⚠️ $text';
    }
    return text;
  }

  String _highlightSender(String sender, String subject, ScanResult scanResult) {
    if (scanResult.suspiciousIndicators.contains('sender_domain_spoofing')) {
      return '⚠️ Suspicious sender: $sender';
    }
    return sender;
  }

  List<String> _highlightBodySnippets(String body, ScanResult scanResult) {
    final suspicious = <String>[];

    // Extract phrases that triggered phishing detection
    const phishingPhrases = [
      'verify your account',
      'confirm your password',
      'update your information',
      'urgent action required',
      'act now',
      'click here immediately',
      'unusual activity detected',
      'temporary suspension',
      'reactivate your account',
    ];

    for (final phrase in phishingPhrases) {
      if (body.toLowerCase().contains(phrase)) {
        suspicious.add('⚠️ "$phrase" detected');
      }
    }

    return suspicious;
  }

  List<Map<String, String>> _highlightUrls(List<String> urls, ScanResult scanResult) {
    return urls.map((url) {
      if (scanResult.suspiciousIndicators.contains('short_urls_or_untrusted_domains')) {
        if (url.contains('bit.ly') || url.contains('t.co') || url.contains('.tk') || url.contains('.ml')) {
          return {
            'url': url,
            'risk': '⚠️ SUSPICIOUS - Shortened or untrusted domain',
          };
        }
      }

      if (scanResult.suspiciousIndicators.contains('url_domain_mismatch')) {
        return {
          'url': url,
          'risk': '⚠️ SUSPICIOUS - Domain mismatch with sender',
        };
      }

      return {
        'url': url,
        'risk': 'Safe',
      };
    }).toList();
  }
}
