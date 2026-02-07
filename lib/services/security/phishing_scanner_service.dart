import '../../models/email_message.dart';
import '../tflite_inference_service.dart';

/// Represents a phishing detection result
class ScanResult {
  final bool isPhishing;
  final double confidence; // 0.0 - 1.0
  final List<String> suspiciousIndicators;
  final String reasoning;

  ScanResult({
    required this.isPhishing,
    required this.confidence,
    required this.suspiciousIndicators,
    required this.reasoning,
  });
}

/// Phishing detection and security scanning service
/// 
/// Integrates with:
/// - TensorFlow Lite phishing classifier
/// - URL analysis service
/// - Explainability service
class PhishingScannerService {
  PhishingScannerService._privateConstructor();
  static final PhishingScannerService instance = PhishingScannerService._privateConstructor();

  /// Scan email for phishing
  /// Returns detailed scan result with confidence and reasons
  Future<ScanResult> scanEmail(EmailMessage email) async {
    try {
      double confidence = 0.0;
      final indicators = <String>[];

      // 1. Run AI Inference
      // We attempt to run the TFLite model. If not ready, we skip it safely.
      final mlService = TFLiteInferenceService.instance;
      if (!mlService.isReady) {
         // Try to load default assets if not loaded yet
         // In production, this should be done at app startup
         await mlService.loadModel('assets/phishing_model.tflite', 'assets/vocab.txt');
      }

      if (mlService.isReady) {
        final mlResult = await mlService.runInference(email);
        confidence = mlResult.phishingProbability;
        if (mlResult.isPhishing) {
          indicators.add('ai_flagged_suspicious_content');
        }
      }

      // 2. Run Heuristic Checks (Rule-based)
      if (_hasSuspiciousKeywords(email.bodyPlain)) {
        indicators.add('suspicious_keywords_found');
        confidence += 0.2; // Boost confidence if keywords match
      }

      if (_hasUrlsFromDifferentDomain(email.from, email.urls)) {
        indicators.add('url_domain_mismatch');
        confidence += 0.3; // Specific high-risk indicator
      }

      if (_hasShortUrlsOrUntrustedDomains(email.urls)) {
        indicators.add('untrusted_urls_found');
        confidence += 0.25;
      }

      // Cap confidence at 1.0
      if (confidence > 1.0) confidence = 1.0;

      final reasoning = _generateReasoning(indicators);

      return ScanResult(
        isPhishing: confidence > 0.5,
        confidence: confidence,
        suspiciousIndicators: indicators,
        reasoning: reasoning,
      );
    } catch (e) {
      return ScanResult(
        isPhishing: false,
        confidence: 0.0,
        suspiciousIndicators: ['error_during_scan'],
        reasoning: 'Error scanning email',
      );
    }
  }

  /// Check for common phishing keywords
  bool _hasSuspiciousKeywords(String body) {
    const keywords = [
      'verify',
      'confirm',
      'urgent',
      'action required',
      'update account',
      'click here',
      'suspicious activity',
      'limited time',
      'reset password',
      'compromise',
    ];

    final lowerBody = body.toLowerCase();
    return keywords.any((keyword) => lowerBody.contains(keyword));
  }

  /// Check if URLs don't match sender domain
  bool _hasUrlsFromDifferentDomain(String from, List<String> urls) {
    if (urls.isEmpty) return false;

    // Extract domain from email
    final parts = from.split('@');
    if (parts.length != 2) return false;
    final senderDomain = parts[1].toLowerCase();

    // Check each URL
    for (final url in urls) {
      if (!url.contains(senderDomain)) {
        return true;
      }
    }

    return false;
  }

  /// Check for shorteners and untrusted domains
  bool _hasShortUrlsOrUntrustedDomains(List<String> urls) {
    const suspiciousPatterns = [
      'bit.ly',
      'tinyurl',
      't.co',
      'ow.ly',
      '.tk',
      '.ml',
      '.ga',
    ];

    return urls.any((url) {
      final lowerUrl = url.toLowerCase();
      return suspiciousPatterns.any((pattern) => lowerUrl.contains(pattern));
    });
  }

  /// Generate human-readable reasoning
  String _generateReasoning(List<String> indicators) {
    if (indicators.isEmpty) {
      return 'Email passed security checks';
    }

    final reasons = <String>[];
    for (final indicator in indicators) {
      switch (indicator) {
        case 'suspicious_keywords_found':
          reasons.add('Contains common phishing keywords');
          break;
        case 'url_domain_mismatch':
          reasons.add('URLs point to different domains than sender');
          break;
        case 'untrusted_urls_found':
          reasons.add('Contains shortened or untrusted URLs');
          break;
        case 'ai_flagged_suspicious_content':
          reasons.add('AI model detected suspicious writing patterns');
          break;
        default:
          break;
      }
    }

    return reasons.join('; ');
  }
}
