import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:workmanager/workmanager.dart';

import '../settings/app_settings_service.dart';
import 'local_notification_service.dart';

const String kBackgroundMailTask = 'background_mail_poll_task';
const String _definedBackendUrl = String.fromEnvironment('BACKEND_URL');

@pragma('vm:entry-point')
void mailPollerCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();

    if (task != kBackgroundMailTask) return true;
    if (!await AppSettingsService.notificationsEnabled()) return true;

    await LocalNotificationService.instance.init();
    final knownIds = await AppSettingsService.getKnownMailIds();

    final baseUrl = _definedBackendUrl.isNotEmpty ? _definedBackendUrl : 'http://10.0.2.2:3000';
    final inboxUri = Uri.parse('$baseUrl/api/inbox');
    final hazardUri = Uri.parse('$baseUrl/api/hazard');

    final responses = await Future.wait([
      http.get(inboxUri, headers: const {'Accept': 'application/json'}),
      http.get(hazardUri, headers: const {'Accept': 'application/json'}),
    ]);

    final allEmails = <Map<String, dynamic>>[];
    for (final response in responses) {
      if (response.statusCode != 200) continue;
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) continue;
      final emails = data['emails'];
      if (emails is! List) continue;
      for (final e in emails) {
        if (e is Map<String, dynamic>) allEmails.add(e);
      }
    }

    allEmails.sort((a, b) {
      final ta = DateTime.tryParse((a['timestamp'] ?? '').toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final tb = DateTime.tryParse((b['timestamp'] ?? '').toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return tb.compareTo(ta);
    });

    for (final email in allEmails.take(10)) {
      final id = (email['id'] ?? '').toString();
      if (id.isEmpty || knownIds.contains(id)) continue;
      knownIds.add(id);

      final riskScore = (email['risk_score'] as num?)?.toDouble() ?? 0;
      final isRisky = riskScore >= 40;
      final payload = jsonEncode({
        'id': id,
        'subject': (email['subject'] ?? '(No Subject)').toString(),
        'sender': (email['sender'] ?? 'Unknown').toString(),
        'body': (email['body'] ?? '').toString(),
        'riskLevel': isRisky ? 'phishing' : 'safe',
        'confidence': (riskScore / 100.0),
        'timestamp': (email['timestamp'] ?? DateTime.now().toIso8601String()).toString(),
        'snippet': (email['body'] ?? '').toString().substring(0, ((email['body'] ?? '').toString().length > 120) ? 120 : (email['body'] ?? '').toString().length),
      });

      await LocalNotificationService.instance.showNewMailNotification(
        sender: (email['sender'] ?? 'Unknown').toString(),
        subject: (email['subject'] ?? '(No Subject)').toString(),
        isRisky: isRisky,
        payload: payload,
      );
    }

    await AppSettingsService.saveKnownMailIds(knownIds);
    return true;
  });
}
