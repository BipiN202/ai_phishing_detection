import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../models/inference_result.dart';

/// LocalDB - simple SQLite wrapper (Native Implementation)
class LocalDB {
  LocalDB._private();
  static final LocalDB instance = LocalDB._private();

  Database? _db;

  Future<void> init() async {
    final path = p.join(await getDatabasesPath(), 'phishing_local.db');
    _db = await openDatabase(
      path, 
      version: 3, 
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE scans (
            id TEXT PRIMARY KEY,
            message TEXT,
            subject TEXT,
            sender TEXT,
            probability REAL,
            is_phishing INTEGER,
            explanation TEXT,
            scanned_at TEXT
          )
        ''');

        // Emails table for secure gateway
        await db.execute('''
          CREATE TABLE emails (
            id TEXT PRIMARY KEY,
            sender TEXT NOT NULL,
            subject TEXT,
            body TEXT,
            status TEXT NOT NULL DEFAULT 'SAFE', -- 'SAFE' or 'QUARANTINED'
            risk_score REAL,
            explanation TEXT,
            raw_payload TEXT,
            received_at TEXT,
            scanned_at TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE scans ADD COLUMN subject TEXT');
          await db.execute('ALTER TABLE scans ADD COLUMN sender TEXT');
        }
        if (oldVersion < 3) {
          // Add emails table for gateway functionality
          await db.execute('''
            CREATE TABLE IF NOT EXISTS emails (
              id TEXT PRIMARY KEY,
              sender TEXT NOT NULL,
              subject TEXT,
              body TEXT,
              status TEXT NOT NULL DEFAULT 'SAFE',
              risk_score REAL,
              explanation TEXT,
              raw_payload TEXT,
              received_at TEXT,
              scanned_at TEXT
            )
          ''');
        }
      },
    );
  }

  Future<void> insertInference(InferenceResult r) async {
    if (_db == null) await init();
    await _db!.insert('scans', {
      'id': r.message.id,
      'message': r.message.bodyPlain,
      'subject': r.message.subject,
      'sender': r.message.from,
      'probability': r.phishingProbability,
      'is_phishing': r.isPhishing ? 1 : 0,
      'explanation': r.explanation.toString(),
      'scanned_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  
  /// Save a scan result directly from the scanner service
  Future<void> saveScan(dynamic email, dynamic scanResult) async {
     if (_db == null) await init();
     
     // Extract values safely
     final id = email.id;
     final body = email.bodyPlain;
     final subject = email.subject;
     final sender = email.from;
     final prob = scanResult.confidence;
     final isPhishing = scanResult.isPhishing;
     final explanation = scanResult.reasoning;
     
     await _db!.insert('scans', {
      'id': id,
      'message': body,
      'subject': subject,
      'sender': sender,
      'probability': prob,
      'is_phishing': isPhishing ? 1 : 0,
      'explanation': explanation,
      'scanned_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> recentScans({int limit = 50}) async {
    if (_db == null) await init();
    return await _db!.query('scans', orderBy: 'scanned_at DESC', limit: limit);
  }

  Future<void> deleteScanById(String id) async {
    if (_db == null) await init();
    await _db!.delete('scans', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearScanHistory() async {
    if (_db == null) await init();
    await _db!.delete('scans');
  }

  /// Insert or update an email record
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
    if (_db == null) await init();
    await _db!.insert('emails', {
      'id': id,
      'sender': sender,
      'subject': subject,
      'body': body,
      'status': status,
      'risk_score': riskScore,
      'explanation': explanation,
      'raw_payload': rawPayload,
      'received_at': receivedAt ?? DateTime.now().toIso8601String(),
      'scanned_at': scannedAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Mark an existing email as quarantined with explanation and risk score
  Future<void> markEmailQuarantined(String id, {required String explanation, required double riskScore, String? rawPayload}) async {
    if (_db == null) await init();
    await _db!.update('emails', {
      'status': 'QUARANTINED',
      'explanation': explanation,
      'risk_score': riskScore,
      'raw_payload': rawPayload,
      'scanned_at': DateTime.now().toIso8601String(),
    }, where: 'id = ?', whereArgs: [id]);
  }

  /// Get inbox (SAFE) emails
  Future<List<Map<String, dynamic>>> inboxEmails({int limit = 100}) async {
    if (_db == null) await init();
    return await _db!.query('emails', where: "status = 'SAFE'", orderBy: 'received_at DESC', limit: limit);
  }

  /// Get quarantined items
  Future<List<Map<String, dynamic>>> quarantinedEmails({int limit = 100}) async {
    if (_db == null) await init();
    return await _db!.query('emails', where: "status = 'QUARANTINED'", orderBy: 'scanned_at DESC', limit: limit);
  }

  /// Fetch a single email by id
  Future<Map<String, dynamic>?> getEmailById(String id) async {
    if (_db == null) await init();
    final rows = await _db!.query('emails', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first;
  }
}
