import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

  Future<Directory> _dir() async {
    final root = await getApplicationDocumentsDirectory();
    final reports = Directory(p.join(root.path, 'safe_reports'));
    if (!reports.existsSync()) {
      reports.createSync(recursive: true);
    }
    return reports;
  }

  Future<List<SafeReportFile>> listReports() async {
    final dir = await _dir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.txt'))
        .toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files
        .map((f) => SafeReportFile(
              id: p.basename(f.path),
              name: p.basename(f.path),
              createdAt: f.lastModifiedSync(),
              bytes: f.lengthSync(),
            ))
        .toList();
  }

  Future<SafeReportFile?> generateSafeReport() async {
    final scans = await LocalDB.instance.recentScans(limit: 200);
    final safe = scans.where((s) => (s['is_phishing'] as int? ?? 0) == 0).toList();
    if (safe.isEmpty) return null;

    final now = DateTime.now();
    final ts =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final fileName = 'safe_report_$ts.txt';
    final file = File(p.join((await _dir()).path, fileName));

    final buffer = StringBuffer()
      ..writeln('AI Phishing Detector - Safe Scan Report')
      ..writeln('Generated: ${now.toIso8601String()}')
      ..writeln('Entries: ${safe.length}')
      ..writeln('Read-only report stored in app sandbox.')
      ..writeln('----------------------------------------');

    for (final row in safe) {
      final subject = (row['subject'] ?? '(No Subject)').toString();
      final sender = (row['sender'] ?? 'Unknown').toString();
      final scannedAt = (row['scanned_at'] ?? '').toString();
      final probability = ((row['probability'] as num?)?.toDouble() ?? 0.0) * 100;
      buffer
        ..writeln('Subject: $subject')
        ..writeln('Sender: $sender')
        ..writeln('Scanned: $scannedAt')
        ..writeln('Risk score: ${probability.toStringAsFixed(1)}%')
        ..writeln('');
    }
    await file.writeAsString(buffer.toString(), flush: true);
    return SafeReportFile(
      id: fileName,
      name: fileName,
      createdAt: now,
      bytes: await file.length(),
    );
  }

  Future<String> readReportContent(String id) async {
    final file = File(p.join((await _dir()).path, id));
    if (!await file.exists()) return 'Report file not found.';
    return file.readAsString();
  }
}
