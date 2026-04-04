import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:convert';
import 'package:workmanager/workmanager.dart';
import 'core/theme/app_theme.dart';
import 'core/models/scan_result.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/scan_email/presentation/scan_email_screen.dart';
import 'features/scan_result/presentation/scan_result_screen.dart';
import 'features/history/presentation/history_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'screens/account_setup_screen.dart';
import 'screens/email_provider_selection_screen.dart';
import 'features/email_detail/presentation/email_detail_screen.dart';
import 'features/dashboard/presentation/safe_inbox_screen.dart';
import 'features/dashboard/presentation/hazard_inbox_screen.dart';
import 'features/dashboard/presentation/data_analytics_screen.dart';
import 'features/files/presentation/files_screen.dart';
import 'services/notification/background_mail_poller.dart';
import 'services/notification/local_notification_service.dart';
import 'services/settings/app_settings_service.dart';

// Global theme notifier for dark mode
final themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await Workmanager().initialize(mailPollerCallbackDispatcher, isInDebugMode: false);
  }
  await LocalNotificationService.instance.init(onNotificationTap: _openEmailDetailFromPayload);
  final notificationsEnabled = await AppSettingsService.notificationsEnabled();
  if (!kIsWeb && notificationsEnabled) {
    await Workmanager().registerPeriodicTask(
      kBackgroundMailTask,
      kBackgroundMailTask,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      initialDelay: const Duration(minutes: 1),
    );
  }

  runApp(const PhishingDetectorApp());

  final launchPayload = await LocalNotificationService.instance.getLaunchPayload();
  if (launchPayload != null && launchPayload.isNotEmpty) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openEmailDetailFromPayload(launchPayload);
    });
  }
}

void _openEmailDetailFromPayload(String payload) {
  try {
    final map = jsonDecode(payload) as Map<String, dynamic>;
    final risk = (map['riskLevel'] ?? 'safe').toString().toLowerCase();
    final level = risk == 'phishing' || risk == 'suspicious' ? RiskLevel.phishing : RiskLevel.safe;
    final item = ScanResult(
      id: (map['id'] ?? '').toString(),
      subject: (map['subject'] ?? '(No Subject)').toString(),
      body: (map['body'] ?? '').toString(),
      sender: (map['sender'] ?? 'Unknown').toString(),
      riskLevel: level,
      confidence: ((map['confidence'] as num?)?.toDouble() ?? 0.0),
      riskFactors: const [],
      suspiciousPhrases: const [],
      timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now(),
      snippet: (map['snippet'] ?? '').toString(),
    );

    appNavigatorKey.currentState?.pushNamed('/email_detail', arguments: item);
  } catch (_) {}
}

class PhishingDetectorApp extends StatelessWidget {
  const PhishingDetectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'AI Phishing Detector',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          debugShowCheckedModeBanner: false,
          home: const SplashScreen(), // Start with splash
          routes: {
            '/provider_selection': (context) => const EmailProviderSelectionScreen(),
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
            '/files': (context) => const FilesScreen(),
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
      // Navigate to provider selection screen to choose email system
      Navigator.of(context).pushReplacementNamed('/provider_selection');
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

