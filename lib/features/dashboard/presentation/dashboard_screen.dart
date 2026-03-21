import 'package:flutter/material.dart';
import '../../../../database/local_db.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../core/widgets/ui/animated_ring.dart';
import '../../compose/presentation/compose_screen.dart';
import '../../history/presentation/history_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../../../services/mail/mail_unified_manager.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // State
  List<ScanResult> _emails = [];
  int _selectedIndex = 0; 
  
  @override
  void initState() {
    super.initState();
    _loadEmails();
    MailUnifiedManager.instance.fetchInbox(maxResults: 30);
    MailUnifiedManager.instance.watchForNewEmails();
  }

  @override
  void dispose() {
    MailUnifiedManager.instance.stopWatching();
    super.dispose();
  }
  
  Future<void> _loadEmails() async {
    // Logic remains same, just fetching data for status
    try {
      final scans = await LocalDB.instance.recentScans(limit: 10);
      final localResults = scans.map((s) => ScanResult.fromMap(s)).toList();
      
      if (mounted) {
        setState(() {
          _emails = localResults;
        });
      }
    } catch (e) {
      print('Dashboard load error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine status
    final threatCount = _emails.where((e) => e.riskLevel == RiskLevel.phishing || e.riskLevel == RiskLevel.suspicious).length;
    final isSystemSafe = threatCount == 0;
    
    // Background Gradient
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // 1. Background
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [const Color(0xFF1A1B2E), const Color(0xFF252741)]
                    : [const Color(0xFFF0F2FA), const Color(0xFFDDE1F5)],
              ),
            ),
          ),
          
          // 2. Decorative Blobs (optional - for glass effect depth)
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),

          // 3. Content
          SafeArea(
            child: _selectedIndex == 0
                ? _buildHomeContent(isSystemSafe, threatCount)
                : _selectedIndex == 1
                    ? const HistoryScreen()
                    : const SettingsScreen(),
          ),
        ],
      ),
      
      // Glass Bottom Navigation
      bottomNavigationBar: _buildGlassBottomNav(),
    );
  }

  Widget _buildHomeContent(bool isSystemSafe, int threatCount) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome Back,',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(
                    'Cyber Guardian',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 22),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.security_rounded, color: Theme.of(context).colorScheme.primary),
              )
            ],
          ),
          
          const SizedBox(height: 40),

          // Status Ring
          AnimatedRing(
            isSafe: isSystemSafe,
            size: 260,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isSystemSafe ? Icons.check_circle_outline : Icons.gpp_bad_outlined,
                  size: 50,
                  color: isSystemSafe ? const Color(0xFF2ECC71) : const Color(0xFFE74C3C),
                ),
                const SizedBox(height: 10),
                Text(
                  isSystemSafe ? 'System Safe' : 'Threats Found',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 5),
                Text(
                  isSystemSafe ? 'Last scan: Just now' : '$threatCount issues detected',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 20),
                
              ],
            ),
          ),

          const SizedBox(height: 50),

          // Grid Options
          LayoutBuilder(
            builder: (context, constraints) {
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                childAspectRatio: 0.85,
                children: [
                  _buildGridItem('Safe Inbox', Icons.mark_email_read, Colors.green, () {
                      Navigator.pushNamed(context, '/safe_inbox');
                  }),
                  _buildGridItem('Compose', Icons.edit_document, Colors.blue, () {
                    // Navigate to scan email (manual) or compose
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ComposeScreen()));
                  }),
                  _buildGridItem('Unsafe Mail', Icons.dangerous, Colors.red, () {
                      Navigator.pushNamed(context, '/hazard_inbox');
                  }),
                  _buildGridItem('Insights', Icons.insights, Colors.purple, () {
                      Navigator.pushNamed(context, '/data_analytics');
                  }),
                  _buildGridItem('History', Icons.history, Colors.indigo, () {
                    // Navigate to History
                     setState(() => _selectedIndex = 1);
                  }),
                  _buildGridItem('Files', Icons.folder_open, Colors.pink, () {
                    Navigator.pushNamed(context, '/files');
                  }),
                ],
              );
            }
          ),
        ],
      ),
    );
  }

  Widget _buildGridItem(String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: GlassContainer(
        padding: const EdgeInsets.all(12),
        borderRadius: 20,
        blur: 10,
        opacity: 0.6,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassBottomNav() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
      child: GlassContainer(
        borderRadius: 30,
        blur: 15,
        opacity: 0.8,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(0, Icons.home_rounded, 'Home'),
            _navItem(1, Icons.history_rounded, 'History'),
            _navItem(2, Icons.settings_rounded, 'Settings'),
          ],
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    final color = isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant;
    
    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.all(isSelected ? 9 : 7),
            decoration: BoxDecoration(
               color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
               shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
