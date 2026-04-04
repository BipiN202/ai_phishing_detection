import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:workmanager/workmanager.dart';
import '../../../../database/local_db.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../services/notification/background_mail_poller.dart';
import '../../../../services/settings/app_settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  String _protectionLevel = 'standard';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final enabled = await AppSettingsService.notificationsEnabled();
    final protection = await AppSettingsService.protectionLevel();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = enabled;
      _protectionLevel = protection;
    });
  }

  Future<void> _pickProtectionLevel() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Standard'),
              subtitle: const Text('Balanced phishing detection'),
              onTap: () => Navigator.pop(context, 'standard'),
            ),
            ListTile(
              title: const Text('Strict'),
              subtitle: const Text('More aggressive threat flagging'),
              onTap: () => Navigator.pop(context, 'strict'),
            ),
            ListTile(
              title: const Text('Relaxed'),
              subtitle: const Text('Fewer warnings, lower sensitivity'),
              onTap: () => Navigator.pop(context, 'relaxed'),
            ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    await AppSettingsService.setProtectionLevel(selected);
    if (!mounted) return;
    setState(() => _protectionLevel = selected);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Protection level set to ${_titleCase(selected)}')),
    );
  }

  Future<void> _clearHistory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear scan history'),
        content: const Text('Delete all locally stored scan history?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear')),
        ],
      ),
    );
    if (confirm != true) return;
    await AppSettingsService.saveKnownMailIds(<String>{});
    await LocalDB.instance.clearScanHistory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Scan history cleared')),
    );
  }

  String _titleCase(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

  Future<void> _onToggleNotifications(bool value) async {
    setState(() => _notificationsEnabled = value);
    await AppSettingsService.setNotificationsEnabled(value);
    if (kIsWeb) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Background notifications are not supported on web.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    if (value) {
      await Workmanager().registerPeriodicTask(
        kBackgroundMailTask,
        kBackgroundMailTask,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
        initialDelay: const Duration(minutes: 1),
      );
    } else {
      await Workmanager().cancelByUniqueName(kBackgroundMailTask);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value ? 'Notifications enabled' : 'Notifications disabled'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
           // Background
           Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [const Color(0xFF1A1B2E), const Color(0xFF252741)]
                    : [const Color(0xFFF0F2FA), const Color(0xFFDDE1F5)],
              ),
            ),
          ),
          
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _buildSection(context, 'General', [
                  SwitchListTile(
                    value: _notificationsEnabled,
                    onChanged: _onToggleNotifications,
                    title: const Text(
                      'Notifications',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    subtitle: const Text('New mail alerts and risk warnings'),
                    secondary: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.notifications_outlined, color: Colors.orange, size: 22),
                    ),
                  ),
                ]),
                
                const SizedBox(height: 24),
                
                _buildSection(context, 'Security', [
                  _buildSettingItem(
                    context,
                    icon: Icons.lock_outline,
                    color: Colors.green,
                    title: 'Privacy & Data',
                    subtitle: 'Clear scan history',
                    onTap: _clearHistory,
                  ),
                  _buildSettingItem(
                    context,
                    icon: Icons.shield_outlined,
                    color: Colors.purple,
                    title: 'Protection Level',
                    subtitle: _titleCase(_protectionLevel),
                    onTap: _pickProtectionLevel,
                  ),
                ]),
                
                const SizedBox(height: 24),
                
                _buildSection(context, 'About', [
                  _buildSettingItem(
                    context,
                    icon: Icons.info_outline,
                    color: Colors.grey,
                    title: 'Version',
                    subtitle: '1.0.0 (Mailhook-only)',
                    onTap: () {},
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 12),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        GlassContainer(
          borderRadius: 24,
          padding: const EdgeInsets.all(8),
          opacity: 0.5,
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _buildSettingItem(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        title, 
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(fontSize: 12)) : null,
      trailing: Icon(Icons.chevron_right, size: 18, color: Theme.of(context).colorScheme.outline),
    );
  }
}
