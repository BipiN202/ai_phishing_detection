import 'dart:convert';

/// Utility for decoding MIME and email body formats
class MimeDecoder {
  /// Decode Base64 string (standard RFC 4648)
  static String decodeBase64(String input) {
    try {
      String normalized = input;
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      final bytes = base64.decode(normalized);
      return utf8.decode(bytes);
    } catch (e) {
      return input;
    }
  }

  /// Decode Base64URL (Gmail format with - and _ instead of + and /)
  static String decodeBase64Url(String input) {
    try {
      String normalized = input.replaceAll('-', '+').replaceAll('_', '/');
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      final bytes = base64.decode(normalized);
      return utf8.decode(bytes);
    } catch (e) {
      return input;
    }
  }

  /// Extract plain text from HTML (basic HTML stripping)
  static String stripHtml(String html) {
    try {
      String text = html;
      text = text.replaceAll(RegExp(r'<script[^>]*>.*?</script>', dotAll: true), '');
      text = text.replaceAll(RegExp(r'<style[^>]*>.*?</style>', dotAll: true), '');
      text = text.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
      text = text.replaceAll(RegExp(r'</p>|</div>|</li>|<li>', caseSensitive: false), '\n');
      text = text.replaceAll(RegExp(r'<[^>]*>'), '');
      text = _decodeHtmlEntities(text);
      text = text.replaceAll(RegExp(r'\n\s*\n'), '\n');
      text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
      return text.trim();
    } catch (e) {
      return html;
    }
  }

  /// Decode common HTML entities
  static String _decodeHtmlEntities(String text) {
    final entities = <String, String>{
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&#39;': "'",
      '&nbsp;': ' ',
      '&copy;': '©',
      '&reg;': '®',
    };

    String result = text;
    entities.forEach((entity, char) {
      result = result.replaceAll(entity, char);
    });

    return result;
  }

  /// Clean and normalize email body text
  static String cleanEmailBody(String body, {bool removeQuotes = true}) {
    try {
      String cleaned = body;

      if (removeQuotes) {
        cleaned = cleaned.replaceAll(RegExp(r'\n--\n.*', dotAll: true), '');
      }

      if (removeQuotes) {
        final lines = cleaned.split('\n');
        cleaned = lines
            .where((line) => !line.trim().startsWith('>'))
            .join('\n');
      }

      cleaned = cleaned.replaceAll(RegExp(r'\n\s*\n\s*\n+'), '\n\n');
      cleaned = cleaned.split('\n').map((line) => line.trimRight()).join('\n');

      return cleaned.trim();
    } catch (e) {
      return body;
    }
  }
}
