import '../models/email_message.dart';

/// ExplainabilityService
/// - Produces a small structured explanation for a message and an inference.
class ExplainabilityService {
  ExplainabilityService._privateConstructor();
  static final ExplainabilityService instance = ExplainabilityService._privateConstructor();

  final List<String> urgencyTerms = ['urgent', 'immediate', 'action required', 'verify', 'update', 'password', 'login'];

  Map<String, dynamic> detectSuspiciousKeywords(EmailMessage msg) {
    final found = <String>[];
    final lower = msg.bodyPlain.toLowerCase();
    for (final t in urgencyTerms) {
      if (lower.contains(t)) found.add(t);
    }
    return {'suspicious_keywords': found};
  }

  Map<String, dynamic> detectMismatchedSender(EmailMessage msg) {
    // Compare sender domain with URLs' domains
    final urlDomains = msg.urls.map((u) {
      try {
        return Uri.parse(u).host;
      } catch (_) {
        return '';
      }
    }).where((d) => d.isNotEmpty).toList();
    final senderDomain = msg.from.split('@').last;
    final mismatches = urlDomains.where((d) => d.isNotEmpty && !d.endsWith(senderDomain)).toList();
    return {'sender_domain': senderDomain, 'mismatched_url_domains': mismatches};
  }

  Map<String, dynamic> detectUntrustedUrls(EmailMessage msg, {List<String>? trustedDomains}) {
    trustedDomains ??= [];
    final untrusted = <String>[];
    for (final u in msg.urls) {
      try {
        final host = Uri.parse(u).host;
        if (!trustedDomains.any((d) => host.endsWith(d))) untrusted.add(u);
      } catch (_) {
        // ignore
      }
    }
    return {'untrusted_urls': untrusted};
  }

  Map<String, dynamic> explain(EmailMessage msg, {List<String>? trustedDomains}) {
    final keywords = detectSuspiciousKeywords(msg);
    final mismatch = detectMismatchedSender(msg);
    final untrusted = detectUntrustedUrls(msg, trustedDomains: trustedDomains);
    return {
      'keywords': keywords['suspicious_keywords'],
      'mismatch': mismatch,
      'untrusted': untrusted['untrusted_urls'],
    };
  }
}
