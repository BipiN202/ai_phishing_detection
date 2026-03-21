import '../../database/local_db.dart';

class SafeReportFile {
  final String id;
  final String name;
  final DateTime createdAt;
  final int bytes;

  const SafeReportFile({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.bytes,
  });
}

class SafeReportStore {
  SafeReportStore._();
  static final SafeReportStore instance = SafeReportStore._();

  final List<Map<String, dynamic>> _reports = [];

  Future<List<SafeReportFile>> listReports() async {
    return _reports
        .map((r) => SafeReportFile(
              id: r['id'] as String,
              name: r['name'] as String,
              createdAt: r['createdAt'] as DateTime,
              bytes: (r['content'] as String).length,
            ))
        .toList();
  }

  Future<SafeReportFile?> generateSafeReport() async {
    final scans = await LocalDB.instance.recentScans(limit: 200);
    final safe = scans.where((s) => (s['is_phishing'] as int? ?? 0) == 0).toList();
    if (safe.isEmpty) return null;

    final now = DateTime.now();
    final id = 'safe_report_${now.millisecondsSinceEpoch}.txt';
    final content = StringBuffer()
      ..writeln('AI Phishing Detector - Safe Scan Report')
      ..writeln('Generated: ${now.toIso8601String()}')
      ..writeln('Entries: ${safe.length}')
      ..writeln('Web preview only (sandboxed app memory).')
      ..writeln('----------------------------------------');
    for (final row in safe) {
      content
        ..writeln('Subject: ${(row['subject'] ?? '(No Subject)')}')
        ..writeln('Sender: ${(row['sender'] ?? 'Unknown')}')
        ..writeln('Scanned: ${(row['scanned_at'] ?? '')}')
        ..writeln('');
    }
    _reports.insert(0, {
      'id': id,
      'name': id,
      'createdAt': now,
      'content': content.toString(),
    });
    return SafeReportFile(id: id, name: id, createdAt: now, bytes: content.length);
  }

  Future<String> readReportContent(String id) async {
    final row = _reports.where((e) => e['id'] == id).cast<Map<String, dynamic>>().toList();
    if (row.isEmpty) return 'Report file not found.';
    return row.first['content'] as String;
  }
}
