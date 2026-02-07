
import 'package:flutter/material.dart';
import '../core/widgets/ui/glass_container.dart';
import '../core/widgets/ui/neumorphic_button.dart';

/// Simplified account screen for Mailhooks-only build.
/// External providers (Gmail/Outlook/Yahoo) and demo mode are intentionally
/// disabled to keep the flow focused on the secure email gateway.
class AccountSetupScreen extends StatelessWidget {
  const AccountSetupScreen({super.key});

  void _continueToDashboard(BuildContext context) {
    Navigator.of(context).pushReplacementNamed('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Account'),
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
                    ? const [Color(0xFF1A1B2E), Color(0xFF252741)]
                    : const [Color(0xFFF0F2FA), Color(0xFFDDE1F5)],
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  Text(
                    'Mailhooks Gateway',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'This build is configured as a secure email gateway.\n\n'
                    'Emails are received via Mailhooks, analysed for phishing on the server, '
                    'and only SAFE messages are shown in your inbox.',
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  GlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    opacity: 0.6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Connected Providers',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'External providers (Gmail, Outlook, Yahoo) are disabled in this demo. '
                          'All inbound emails come from your Mailhooks address:',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'inbox@aiphishingdetector.mailhooks.email',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  NeumorphicButton(
                    onPressed: () => _continueToDashboard(context),
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: 30,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Continue to Inbox',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward, color: Colors.white),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
