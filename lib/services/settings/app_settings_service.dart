import 'package:shared_preferences/shared_preferences.dart';

class AppSettingsService {
  AppSettingsService._();

  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _knownMailIdsKey = 'known_mail_ids';
  static const String _protectionLevelKey = 'protection_level';

  static Future<bool> notificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_notificationsEnabledKey) ?? true;
  }

  static Future<void> setNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notificationsEnabledKey, enabled);
  }

  static Future<Set<String>> getKnownMailIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_knownMailIdsKey) ?? const <String>[]).toSet();
  }

  static Future<void> saveKnownMailIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    // Keep storage bounded.
    final trimmed = ids.take(1000).toList();
    await prefs.setStringList(_knownMailIdsKey, trimmed);
  }

  static Future<String> protectionLevel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_protectionLevelKey) ?? 'standard';
  }

  static Future<void> setProtectionLevel(String level) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_protectionLevelKey, level);
  }
}
