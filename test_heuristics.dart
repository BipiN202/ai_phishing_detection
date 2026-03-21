import 'dart:io';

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

  @override
  String toString() {
    return 'isPhishing: $isPhishing, confidence: $confidence\nindicators: $suspiciousIndicators\nreasoning: $reasoning';
  }
}

class TestScanner {
  // Basic brand keyword database for local heuristics
  static const Map<String, Map<String, dynamic>> _brandDatabase = {
    'microsoft': {
      'keywords': ['microsoft', 'office365', 'outlook', 'onedrive', 'windows'],
      'domains': ['microsoft.com', 'office.com', 'live.com', 'onedrive.com'],
      'typos': ['mircosoft', 'micorsoft', 'nicrosoft', 'onedrive-docs']
    },
    'google': {
      'keywords': ['google', 'gmail', 'youtube', 'workspace'],
      'domains': ['google.com', 'gmail.com', 'youtube.com'],
      'typos': ['gogle', 'gooogle', 'goqle']
    },
    'apple': {
      'keywords': ['apple', 'icloud', 'itunes', 'appleid'],
      'domains': ['apple.com', 'icloud.com'],
      'typos': ['aple', 'appie', 'appIe']
    },
    'amazon': {
      'keywords': ['amazon', 'prime', 'aws'],
      'domains': ['amazon.com', 'aws.amazon.com'],
      'typos': ['amzon', 'amazn', 'arnazon']
    },
    'paypal': {
      'keywords': ['paypal', 'pay pal'],
      'domains': ['paypal.com'],
      'typos': ['paypel', 'paypaI']
    },
    'bank': {
      'keywords': ['bank', 'chase', 'wells fargo', 'bofa', 'citibank'],
      'domains': ['chase.com', 'wellsfargo.com', 'bankofamerica.com', 'citi.com'],
      'typos': ['chase-security', 'wellsfarg0']
    }
  };

  static final List<RegExp> _urgencyPatterns = [
    RegExp(r'within\s+\d+\s+(hour|minute|day)s?', caseSensitive: false),
    RegExp(r'immediately|urgent|asap|right now', caseSensitive: false),
    RegExp(r'act now|action required|respond now', caseSensitive: false),
    RegExp(r'expire|expir(ed|ing)|suspension', caseSensitive: false),
    RegExp(r'limited time|time.sensitive', caseSensitive: false),
    RegExp(r'failure to (act|respond|verify)', caseSensitive: false)
  ];

  static final List<RegExp> _threatPatterns = [
    RegExp(r'account (will be )?(suspend|clos|lock|terminat)', caseSensitive: false),
    RegExp(r'lose access|permanent(ly)? (clos|delet)', caseSensitive: false),
    RegExp(r'legal action|court|lawsuit', caseSensitive: false),
    RegExp(r'unauthorized (access|activity|transaction)', caseSensitive: false)
  ];

  ScanResult scanEmail({
    required String subject,
    required String bodyPlain,
    required String fromEmail,
    required List<String> urls,
  }) {
    double heuristicScore = 0.0;
    final indicators = <String>[];
    final List<String> verboseReasons = [];

    final String combinedText = '$subject\n$bodyPlain'.toLowerCase();

    // 1. Run Typosquatting & Domain Checks
    for (final url in urls) {
      final domain = _extractDomain(url);
      final typoCheck = _checkTyposquatting(domain);
      if (typoCheck != null) {
        indicators.add('typosquatting_detected');
        verboseReasons.add(typoCheck);
        heuristicScore += 0.5;
      }
    }

    // 2. Run Brand Impersonation Check
    final impersonationCheck = _checkBrandImpersonation(combinedText, fromEmail, urls);
    if (impersonationCheck.isNotEmpty) {
      indicators.add('brand_impersonation');
      verboseReasons.addAll(impersonationCheck);
      heuristicScore += 0.4;
    }

    // 3. Urgency and Threats
    int urgencyMatches = 0;
    int threatMatches = 0;
    
    for (final pattern in _urgencyPatterns) {
      if (pattern.hasMatch(combinedText)) urgencyMatches++;
    }
    for (final pattern in _threatPatterns) {
      if (pattern.hasMatch(combinedText)) threatMatches++;
    }

    print("Urgency matches: $urgencyMatches");
    print("Threat matches: $threatMatches");

    heuristicScore += (urgencyMatches * 0.3);
    heuristicScore += (threatMatches * 0.4);

    if (urgencyMatches > 0) verboseReasons.add('Urgency tactics used');
    if (threatMatches > 0) verboseReasons.add('Threatening language used');

    if (_hasShortUrlsOrUntrustedDomains(urls)) {
      indicators.add('untrusted_urls_found');
      verboseReasons.add('Contains shortened or untrusted URLs (/bit.ly, .tk, etc)');
      heuristicScore += 0.25;
    }

    if (heuristicScore > 1.0) heuristicScore = 1.0;

    String reasoning = verboseReasons.isEmpty 
        ? 'Email passed security checks' 
        : verboseReasons.join('; ');

    return ScanResult(
      isPhishing: heuristicScore >= 0.5,
      confidence: heuristicScore,
      suspiciousIndicators: indicators,
      reasoning: reasoning,
    );
  }

  String _extractDomain(String urlString) {
    try {
      final uri = Uri.parse(urlString);
      return uri.host.toLowerCase();
    } catch (e) {
      return '';
    }
  }

  int _levenshteinDistance(String s1, String s2) {
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    List<List<int>> matrix = List.generate(
        s2.length + 1, (i) => List.filled(s1.length + 1, 0));

    for (int i = 0; i <= s2.length; i++) matrix[i][0] = i;
    for (int j = 0; j <= s1.length; j++) matrix[0][j] = j;

    for (int i = 1; i <= s2.length; i++) {
      for (int j = 1; j <= s1.length; j++) {
        if (s2[i - 1] == s1[j - 1]) {
          matrix[i][j] = matrix[i - 1][j - 1];
        } else {
          int min = matrix[i - 1][j - 1];
          if (matrix[i][j - 1] < min) min = matrix[i][j - 1];
          if (matrix[i - 1][j] < min) min = matrix[i - 1][j];
          matrix[i][j] = min + 1;
        }
      }
    }
    return matrix[s2.length][s1.length];
  }

  String? _checkHomoglyphs(String domain) {
    const homoglyphs = {
      'l': ['I', '1', '|'],
      'o': ['0', 'O'],
      'm': ['rn'],
      'w': ['vv'],
      'g': ['q'],
      'b': ['d'],
      'i': ['l', '1']
    };

    for (var entry in homoglyphs.entries) {
      for (var sub in entry.value) {
        if (domain.contains(sub)) return sub;
      }
    }
    return null;
  }

  String? _checkTyposquatting(String domain) {
    if (domain.isEmpty) return null;

    for (var brandEntry in _brandDatabase.entries) {
      final brandData = brandEntry.value;
      
      for (final typo in brandData['typos'] as List<String>) {
        if (domain.contains(typo)) return 'Typosquatting: Domain contains known typo "$typo"';
      }

      for (final legit in brandData['domains'] as List<String>) {
        final distance = _levenshteinDistance(domain, legit);
        final threshold = (legit.length * 0.2).floor() >= 2 ? (legit.length * 0.2).floor() : 2;

        if (distance > 0 && distance <= threshold) {
           return 'Typosquatting: Similar to $legit (distance: $distance)';
        }
      }

      final homoglyphSub = _checkHomoglyphs(domain);
      if (homoglyphSub != null) {
          for (final legit in brandData['domains'] as List<String>) {
             if (domain.replaceAll(homoglyphSub, '') == legit.replaceAll(RegExp(r'[a-z]'), '')) {
                return 'Homoglyph attack detected on $legit';
             }
          }
      }
    }
    return null;
  }

  List<String> _checkBrandImpersonation(String text, String fromEmail, List<String> urls) {
     final impersonations = <String>[];

     for (var brandEntry in _brandDatabase.entries) {
        final brand = brandEntry.key;
        final brandData = brandEntry.value;

        bool mentionsBrand = false;
        for (final kw in brandData['keywords'] as List<String>) {
            if (text.contains(kw)) {
                mentionsBrand = true;
                break;
            }
        }

        if (mentionsBrand) {
            String senderDomain = '';
            if (fromEmail.contains('@')) {
               senderDomain = fromEmail.split('@')[1].toLowerCase();
            }

            bool isLegitSender = false;
            for (final legit in brandData['domains'] as List<String>) {
               if (senderDomain == legit || senderDomain.endsWith('.$legit')) {
                   isLegitSender = true;
                   break;
               }
            }

            if (!isLegitSender && senderDomain.isNotEmpty) {
                 impersonations.add('Mentions \$brand but sender domain is \$senderDomain');
            }

            for (final url in urls) {
                final domain = _extractDomain(url);
                if (domain.isEmpty) continue;

                bool isLegitUrl = false;
                for (final legit in brandData['domains'] as List<String>) {
                   if (domain == legit || domain.endsWith('.\$legit')) {
                       isLegitUrl = true;
                       break;
                   }
                }

                if (!isLegitUrl) {
                    impersonations.add('Mentions \$brand but links to \$domain');
                }
            }
        }
     }
     return impersonations;
  }

  bool _hasShortUrlsOrUntrustedDomains(List<String> urls) {
    const suspiciousPatterns = ['.tk', '.ml', '.ga', '.cf', '.gq', '.xyz', '.top', 'bit.ly', 'tinyurl.com', 't.co'];

    return urls.any((url) {
      final lowerUrl = url.toLowerCase();
      return suspiciousPatterns.any((pattern) => lowerUrl.contains(pattern));
    });
  }
}

void main() {
  final scanner = TestScanner();
  
  final res = scanner.scanEmail(
    subject: 'Security Alert',
    bodyPlain: '''Dear Customer,

We detected unusual activity on your bank account.
Your account has been temporarily suspended for security reasons.

To restore access immediately, please verify your account information using the secure link below:

http://bank-verification-secure-login.com/verify

Failure to verify within 24 hours will result in permanent account suspension.

Thank you,
Security Team''',
    fromEmail: 'security@bank-alert-support.com',
    urls: ['http://bank-verification-secure-login.com/verify'],
  );
  
  print(res);
}
