/// Utility for extracting URLs from email bodies
/// 
/// Supports:
/// - HTTP/HTTPS URLs
/// - FTP URLs
/// - Mailto links
/// - URL decoding for obfuscated URLs
class UrlExtractor {
  /// Regex pattern for matching URLs
  static final _urlRegex = RegExp(
    r'https?://[^\s\)<>\[\]{}|\\^`"]*|ftp://[^\s\)<>\[\]{}|\\^`"]*',
    caseSensitive: false,
  );

  /// Regex pattern for matching email addresses
  static final _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
    caseSensitive: false,
  );

  /// Extract all URLs from plain text
  /// 
  /// Returns a list of unique URLs found in the text.
  static List<String> extractUrls(String text) {
    if (text.isEmpty) return [];

    final urls = <String>{};
    final matches = _urlRegex.allMatches(text);

    for (final match in matches) {
      var url = match.group(0) ?? '';
      // Clean up trailing punctuation that's likely not part of the URL
      url = _cleanTrailingPunctuation(url);
      if (url.isNotEmpty && _isValidUrl(url)) {
        urls.add(url);
      }
    }

    return urls.toList();
  }

  /// Extract email addresses from text
  static List<String> extractEmailAddresses(String text) {
    if (text.isEmpty) return [];

    final emails = <String>{};
    final matches = _emailRegex.allMatches(text);

    for (final match in matches) {
      final email = match.group(0) ?? '';
      if (email.isNotEmpty) {
        emails.add(email.toLowerCase());
      }
    }

    return emails.toList();
  }

  /// Extract domain from URL
  static String extractDomain(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host.isEmpty ? url : uri.host;
    } catch (e) {
      return '';
    }
  }

  /// Extract domain from email address
  static String extractDomainFromEmail(String email) {
    try {
      if (!email.contains('@')) return '';
      return email.split('@').last.toLowerCase();
    } catch (e) {
      return '';
    }
  }

  /// Check if URL has suspicious characteristics
  static bool isSuspiciousUrl(String url) {
    // IP address-based URLs are suspicious
    if (RegExp(r'http[s]?://\d+\.\d+\.\d+\.\d+').hasMatch(url)) {
      return true;
    }

    // Suspicious TLDs
    const suspiciousTlds = ['.tk', '.ml', '.ga', '.cf', '.gq', '.zip', '.loan'];
    if (suspiciousTlds.any((tld) => url.toLowerCase().endsWith(tld))) {
      return true;
    }

    // Bit shorteners
    if (url.contains('bit.ly') ||
        url.contains('tinyurl.com') ||
        url.contains('t.co') ||
        url.contains('ow.ly')) {
      return true;
    }

    // Many @'s (obfuscation attempt)
    if (url.split('@').length > 2) {
      return true;
    }

    return false;
  }

  /// Clean trailing punctuation from URLs
  static String _cleanTrailingPunctuation(String url) {
    // Remove common trailing punctuation that's not part of URLs
    while (url.isNotEmpty && [')', '}', ']', '.', ',', ';', ':'].contains(url[url.length - 1])) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  /// Basic URL validation
  static bool _isValidUrl(String url) {
    try {
      Uri.parse(url);
      return url.startsWith('http://') || url.startsWith('https://') || url.startsWith('ftp://');
    } catch (e) {
      return false;
    }
  }

  /// Normalize URL (add https if missing, remove trailing slash)
  static String normalizeUrl(String url) {
    url = url.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://') && !url.startsWith('ftp://')) {
      url = 'https://$url';
    }
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  /// Decode URL-encoded strings (for obfuscated URLs)
  static String decodeUrl(String url) {
    try {
      return Uri.decodeFull(url);
    } catch (e) {
      return url;
    }
  }

  /// Check if two URLs are from the same domain
  static bool areSameDomain(String url1, String url2) {
    final domain1 = extractDomain(url1).toLowerCase();
    final domain2 = extractDomain(url2).toLowerCase();
    return domain1.isNotEmpty && domain1 == domain2;
  }

  /// Check if URL domain matches email domain
  static bool doesUrlMatchEmailDomain(String url, String email) {
    final urlDomain = extractDomain(url).toLowerCase();
    final emailDomain = extractDomainFromEmail(email).toLowerCase();
    return urlDomain.isNotEmpty && emailDomain.isNotEmpty && urlDomain == emailDomain;
  }
}
