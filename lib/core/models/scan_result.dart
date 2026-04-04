enum RiskLevel {
  safe,
  suspicious,
  phishing,
  unknown
}

class ScanResult {
  final String id;
  final String subject;
  final String body;
  final String sender;
  final RiskLevel riskLevel;
  final double confidence;
  final List<String> riskFactors;
  final List<String> suspiciousPhrases;
  final DateTime timestamp;
  final String snippet; // Added for UI

  const ScanResult({
    required this.id,
    required this.subject,
    required this.body,
    required this.sender,
    required this.riskLevel,
    required this.confidence,
    required this.riskFactors,
    required this.suspiciousPhrases,
    required this.timestamp,
    this.snippet = '', // Default empty if not provided
  });

  // Getter for easy UI checks
  bool get isPhishing => riskLevel == RiskLevel.phishing || riskLevel == RiskLevel.suspicious;
  bool get isSafe => riskLevel == RiskLevel.safe;

  /// From backend GET /api/inbox email shape: id, sender, subject, body, status, risk_score, explanation, timestamp
  factory ScanResult.fromInboxApi(Map<String, dynamic> map) {
    final urls = (map['urls'] is List)
        ? (map['urls'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final explanation = map['explanation'] as String? ?? '';

    final body = map['body'] as String? ?? '';
    final timestampStr = map['timestamp'] as String? ?? DateTime.now().toIso8601String();
    final riskScore = (map['risk_score'] as num?)?.toDouble() ?? 0;
    
    RiskLevel riskLevel;
    if (riskScore >= 70) {
      riskLevel = RiskLevel.phishing;
    } else if (riskScore >= 40) {
      riskLevel = RiskLevel.suspicious;
    } else {
      riskLevel = RiskLevel.safe;
    }
    
    return ScanResult(
      id: map['id'] as String? ?? '',
      subject: map['subject'] as String? ?? '(No Subject)',
      body: body,
      sender: map['sender'] as String? ?? 'Unknown',
      riskLevel: riskLevel,
      // `confidence` is treated as phishing risk probability (0.0 - 1.0)
      confidence: riskScore / 100,
      riskFactors: explanation.isNotEmpty ? [explanation] : [],
      suspiciousPhrases: urls,
      timestamp: DateTime.tryParse(timestampStr) ?? DateTime.now(),
      snippet: body.length > 100 ? '${body.substring(0, 100)}...' : body,
    );
  }

  /// From backend GET /api/hazard email shape: id, sender, subject, body, status, risk_score, explanation, timestamp
  /// Quarantined emails are marked as phishing/suspicious based on risk_score
  factory ScanResult.fromHazardApi(Map<String, dynamic> map) {
    final urls = (map['urls'] is List)
        ? (map['urls'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final body = map['body'] as String? ?? '';
    final timestampStr = map['timestamp'] as String? ?? DateTime.now().toIso8601String();
    final riskScore = (map['risk_score'] as num?)?.toDouble() ?? 0;
    final explanation = map['explanation'] as String? ?? '';
    
    // Determine risk level based on risk_score
    RiskLevel riskLevel;
    if (riskScore >= 70) {
      riskLevel = RiskLevel.phishing;
    } else if (riskScore >= 40) {
      riskLevel = RiskLevel.suspicious;
    } else {
      riskLevel = RiskLevel.safe;
    }
    
    return ScanResult(
      id: map['id'] as String? ?? '',
      subject: map['subject'] as String? ?? '(No Subject)',
      body: body,
      sender: map['sender'] as String? ?? 'Unknown',
      riskLevel: riskLevel,
      confidence: riskScore / 100,
      riskFactors: explanation.isNotEmpty ? [explanation] : [],
      suspiciousPhrases: urls,
      timestamp: DateTime.tryParse(timestampStr) ?? DateTime.now(),
      snippet: body.length > 100 ? '${body.substring(0, 100)}...' : body,
    );
  }

  // DB Serialization
  factory ScanResult.fromMap(Map<String, dynamic> map) {
    final explanation = map['explanation'] as String? ?? '';
    return ScanResult(
      id: map['id'] as String,
      subject: map['subject'] as String? ?? '(No Subject)', 
      body: map['message'] as String? ?? '', 
      sender: map['sender'] as String? ?? 'Unknown',
      riskLevel: _parseRisk(map['is_phishing']),
      confidence: (map['probability'] as num?)?.toDouble() ?? 0.0,
      riskFactors: explanation.isNotEmpty ? [explanation] : [],
      suspiciousPhrases: [],
      timestamp: DateTime.parse(map['scanned_at'] as String),
      snippet: (map['message'] as String? ?? '').length > 100 
          ? (map['message'] as String).substring(0, 100) 
          : (map['message'] as String? ?? ''),
    );
  }

  static RiskLevel _parseRisk(dynamic isPhishingVal) {
    // LocalDB stores 'is_phishing' as INTEGER (1 or 0) from inference
    if (isPhishingVal == 1) return RiskLevel.phishing;
    if (isPhishingVal == 0) return RiskLevel.safe;
    return RiskLevel.unknown;
  }

  // Mock data factory
  factory ScanResult.mockSafe() {
    return ScanResult(
      id: '1',
      subject: 'Welcome to our newsletter',
      body: 'Thank you for subscribing...',
      sender: 'newsletter@company.com',
      riskLevel: RiskLevel.safe,
      confidence: 0.95,
      riskFactors: [],
      suspiciousPhrases: [],
      timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      snippet: 'Thank you for subscribing to our newsletter...',
    );
  }

  factory ScanResult.mockPhishing() {
    return ScanResult(
      id: '2',
      subject: 'Urgent: Verify Now',
      body: 'Click here...',
      sender: 'support@fake.com',
      riskLevel: RiskLevel.phishing,
      confidence: 0.87,
      riskFactors: ['Urgent', 'Bad Link'],
      suspiciousPhrases: ['verify now'],
      timestamp: DateTime.now().subtract(const Duration(hours: 1)),
      snippet: 'Your account is compromised. Click here...',
    );
  }
}