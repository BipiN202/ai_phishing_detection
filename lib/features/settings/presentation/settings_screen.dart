import 'package:flutter/material.dart';
import '../../../../core/widgets/ui/glass_container.dart';
// MailUnifiedManager and demo simulators are disabled in Mailhooks-only build.

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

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
                  _buildSettingItem(
                    context,
                    icon: Icons.notifications_outlined,
                    color: Colors.orange,
                    title: 'Notifications',
                    subtitle: 'Alerts and updates',
                    onTap: () {},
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
                    onTap: () {},
                  ),
                  _buildSettingItem(
                    context,
                    icon: Icons.shield_outlined,
                    color: Colors.purple,
                    title: 'Protection Level',
                    subtitle: 'Standard',
                    onTap: () {},
                  ),
                ]),
                
                const SizedBox(height: 24),
                
                _buildSection(context, 'About', [
                  _buildSettingItem(
                    context,
                    icon: Icons.info_outline,
                    color: Colors.grey,
                    title: 'Version',
                    subtitle: '1.0.0 (Mailhooks Gateway)',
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
