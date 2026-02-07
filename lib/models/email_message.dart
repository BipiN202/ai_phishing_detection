import 'attachment.dart';

/// Status of the phishing scan for an email
enum ScanStatus {
  unscanned,
  processing,
  safe,
  suspicious,
  dangerous,
}

/// Unified email message model representing emails from any provider
/// 
/// This model normalizes emails from Gmail, Outlook, Yahoo, and generic IMAP
/// providers into a single consistent structure. All provider-specific services
/// convert their responses into this model.
class EmailMessage {
  /// Unique message ID (provided by mail provider)
  final String id;

  /// Mail provider: 'gmail', 'outlook', 'yahoo', or other IMAP provider domain
  final String provider;

  /// Sender email address
  final String from;

  /// Sender display name (if available)
  final String? fromName;

  /// Email subject line
  final String subject;

  /// Plain text body (decoded and stripped of formatting)
  final String bodyPlain;

  /// HTML body (if available from provider)
  final String? bodyHtml;

  /// Message receive date
  final DateTime date;

  /// Brief preview/snippet of the message (usually first 100 chars)
  final String snippet;

  /// All URLs extracted from the email body
  final List<String> urls;

  /// Email attachments
  final List<Attachment> attachments;

  /// Whether the message has been read
  final bool isRead;

  /// Whether the message is starred/flagged
  final bool isStarred;

  /// Labels or folder names (Gmail labels, Outlook categories, etc.)
  final List<String> labels;

  /// Conversation/Thread ID (for grouping related messages)
  final String? threadId;

  /// Provider-specific full message ID or resource ID
  final String? providerMessageId;

  /// Internal app ID for database storage
  late String appId;

  /// Current status of the phishing scan
  ScanStatus scanStatus;

  /// Confidence score of phishing (0.0 to 1.0)
  double phishingConfidence;

  /// List of suspicious indicators found
  List<String> suspiciousIndicators;

  /// Human-readable reasoning for the scan result
  String? scanReasoning;

  EmailMessage({
    required this.id,
    required this.provider,
    required this.from,
    required this.subject,
    required this.bodyPlain,
    required this.date,
    required this.snippet,
    required this.urls,
    this.fromName,
    this.bodyHtml,
    this.attachments = const [],
    this.isRead = false,
    this.isStarred = false,
    this.labels = const [],
    this.threadId,
    this.providerMessageId,
    this.scanStatus = ScanStatus.unscanned,
    this.phishingConfidence = 0.0,
    this.suspiciousIndicators = const [],
    this.scanReasoning,
  }) {
    // Generate app ID if not provided
    appId = '$provider:$id';
  }

  /// Convert to JSON for database storage
  Map<String, dynamic> toJson() => {
        'id': id,
        'provider': provider,
        'from': from,
        'fromName': fromName,
        'subject': subject,
        'bodyPlain': bodyPlain,
        'bodyHtml': bodyHtml,
        'date': date.toIso8601String(),
        'snippet': snippet,
        'urls': urls.join('|'),
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'isRead': isRead ? 1 : 0,
        'isStarred': isStarred ? 1 : 0,
        'labels': labels.join('|'),
        'threadId': threadId,
        'providerMessageId': providerMessageId,
        'appId': appId,
        'scanStatus': scanStatus.index,
        'phishingConfidence': phishingConfidence,
        'suspiciousIndicators': suspiciousIndicators.join('|'),
        'scanReasoning': scanReasoning,
      };

  /// Create from JSON (for database retrieval)
  factory EmailMessage.fromJson(Map<String, dynamic> json) {
    return EmailMessage(
      id: json['id'] as String,
      provider: json['provider'] as String,
      from: json['from'] as String,
      fromName: json['fromName'] as String?,
      subject: json['subject'] as String,
      bodyPlain: json['bodyPlain'] as String,
      bodyHtml: json['bodyHtml'] as String?,
      date: DateTime.parse(json['date'] as String),
      snippet: json['snippet'] as String,
      urls: (json['urls'] as String? ?? '').split('|').where((u) => u.isNotEmpty).toList(),
      attachments: (json['attachments'] as List?)
              ?.map((a) => Attachment.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
      isRead: (json['isRead'] as int?) == 1,
      isStarred: (json['isStarred'] as int?) == 1,
      labels: (json['labels'] as String? ?? '').split('|').where((l) => l.isNotEmpty).toList(),
      threadId: json['threadId'] as String?,
      providerMessageId: json['providerMessageId'] as String?,
      scanStatus: ScanStatus.values[json['scanStatus'] as int? ?? 0],
      phishingConfidence: (json['phishingConfidence'] as num? ?? 0.0).toDouble(),
      suspiciousIndicators: (json['suspiciousIndicators'] as String? ?? '').split('|').where((s) => s.isNotEmpty).toList(),
      scanReasoning: json['scanReasoning'] as String?,
    );
  }

  /// Get first N characters of body as snippet
  String getSnippet({int maxLength = 100}) {
    final text = bodyPlain.replaceAll('\n', ' ').trim();
    if (text.length > maxLength) {
      return '${text.substring(0, maxLength)}...';
    }
    return text;
  }

  /// Check if this email contains any suspicious indicators
  bool hasSuspiciousIndicators() {
    return suspiciousIndicators.isNotEmpty || phishingConfidence > 0.5;
  }

  @override
  String toString() => 'EmailMessage('
      'id: $id, '
      'provider: $provider, '
      'from: $from, '
      'subject: $subject, '
      'status: ${scanStatus.name}'
      ')';
}
