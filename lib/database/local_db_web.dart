import 'dart:async';
import '../models/inference_result.dart';

/// LocalDB - In-memory Mock (Web/Stub Implementation)
class LocalDB {
  LocalDB._private();
  static final LocalDB instance = LocalDB._private();

  // In-memory storage for Web
  final List<Map<String, dynamic>> _mockStore = [];
  final List<Map<String, dynamic>> _emailsStore = [];

  Future<void> init() async {
    // No-op for memory store
    print('WEB MODE: LocalDB initialized (In-Memory)');
  }

  /// Insert or update an email record (in-memory)
  Future<void> upsertEmail({
    required String id,
    required String sender,
    String? subject,
    String? body,
    String status = 'SAFE',
    double? riskScore,
    String? explanation,
    String? rawPayload,
    String? receivedAt,
    String? scannedAt,
  }) async {
    final rec = {
      'id': id,
      'sender': sender,
      'subject': subject,
      'body': body,
      'status': status,
      'risk_score': riskScore,
      'explanation': explanation,
      'raw_payload': rawPayload,
      'received_at': receivedAt ?? DateTime.now().toIso8601String(),
      'scanned_at': scannedAt
    };
    // replace if exists
    final idx = _emailsStore.indexWhere((e) => e['id'] == id);
    if (idx >= 0) {
      _emailsStore[idx] = rec;
    } else {
      _emailsStore.insert(0, rec);
    }
  }

  Future<List<Map<String, dynamic>>> inboxEmails({int limit = 100}) async {
    return _emailsStore.where((e) => e['status'] == 'SAFE').take(limit).toList();
  }

  Future<List<Map<String, dynamic>>> quarantinedEmails({int limit = 100}) async {
    return _emailsStore.where((e) => e['status'] == 'QUARANTINED').take(limit).toList();
  }

  Future<void> insertInference(InferenceResult r) async {
    _mockStore.insert(0, {
      'id': r.message.id,
      'message': r.message.bodyPlain,
      'probability': r.phishingProbability,
      'is_phishing': r.isPhishing ? 1 : 0,
      'explanation': r.explanation.toString(),
      'scanned_at': DateTime.now().toIso8601String(),
    });
    
    // Simple cap
    if (_mockStore.length > 100) {
      _mockStore.removeLast();
    }
  }

  /// Save a scan result directly from the scanner service
  Future<void> saveScan(dynamic email, dynamic scanResult) async {
     final id = email.id;
     final body = email.bodyPlain;
     final prob = scanResult.confidence;
     final isPhishing = scanResult.isPhishing;
     final explanation = scanResult.reasoning;
     
     _mockStore.insert(0, {
      'id': id,
      'message': body,
      'probability': prob,
      'is_phishing': isPhishing ? 1 : 0,
      'explanation': explanation,
      'scanned_at': DateTime.now().toIso8601String(),
    });
    
    if (_mockStore.length > 100) {
      _mockStore.removeLast();
    }
  }

  Future<List<Map<String, dynamic>>> recentScans({int limit = 50}) async {
    // Return copy to avoid mutation issues
    return _mockStore.take(limit).toList();
  }

  Future<void> deleteScanById(String id) async {
    _mockStore.removeWhere((row) => (row['id'] ?? '').toString() == id);
  }

  Future<void> clearScanHistory() async {
    _mockStore.clear();
  }
}
