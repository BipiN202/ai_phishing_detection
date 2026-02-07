import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/scan_email/presentation/scan_email_screen.dart';
import 'features/scan_result/presentation/scan_result_screen.dart';
import 'features/history/presentation/history_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'screens/account_setup_screen.dart';
import 'features/email_detail/presentation/email_detail_screen.dart';
import 'features/dashboard/presentation/safe_inbox_screen.dart';
import 'features/dashboard/presentation/hazard_inbox_screen.dart';
import 'features/dashboard/presentation/data_analytics_screen.dart';

// Global theme notifier for dark mode
final themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

void main() {
  runApp(const PhishingDetectorApp());
}

class PhishingDetectorApp extends StatelessWidget {
  const PhishingDetectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'AI Phishing Detector',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          debugShowCheckedModeBanner: false,
          home: const SplashScreen(), // Start with splash
          routes: {
            '/dashboard': (context) => const DashboardScreen(),
            '/scan': (context) => const ScanEmailScreen(),
            '/result': (context) => const ScanResultScreen(),
            '/history': (context) => const HistoryScreen(),
            '/settings': (context) => const SettingsScreen(),
            '/account_setup': (context) => const AccountSetupScreen(),
            '/email_detail': (context) => const EmailDetailScreen(),
            '/safe_inbox': (context) => const SafeInboxScreen(),
            '/hazard_inbox': (context) => const HazardInboxScreen(),
            '/data_analytics': (context) => const DataAnalyticsScreen(),
          },
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    _controller.forward();

    // After a short splash, go directly to dashboard.
    // In this Mailhooks-focused build we do NOT require connecting
    // Outlook/Gmail accounts on first run.
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    // Wait for animation + at least 2 seconds total
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      // Always start at dashboard; Mailhooks inbox is available without
      // external account setup.
      Navigator.of(context).pushReplacementNamed('/dashboard');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.secondary,
            ],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // App logo: shield with email icon
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onPrimary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.security,
                    size: 60,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'AI Phishing Detector',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Private AI Protection',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimary.withOpacity(0.8),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
