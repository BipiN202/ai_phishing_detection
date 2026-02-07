# AI Phishing Detector - Quick Start Guide

## Getting Started: 5-Minute Integration

### Step 1: Add to Your Widget

---

## Inbound Mailhook (mailhooks) Setup 🔧

This project ships a minimal mailhook receiver at `POST /api/inbound-webhook` (server/index.js) which expects a provider to POST JSON with basic fields (`from`, `to`, `subject`, `text`, `html`).

- For extra security enable HMAC verification: set `WEBHOOK_SECRET` in your server `.env` and configure your mail provider to compute HMAC-SHA256 of the raw JSON body and include it in header `x-mailhook-signature` (hex encoded).
- Quarantined messages are saved to `data/quarantine/` with a short explanation; non-phishing messages are stored in `data/inbound/`.

Keep privacy in mind: the server stores only necessary metadata by default; raw bodies are stored only for quarantined messages (consider encrypting them in production).

---

### Step 1: Add to Your Widget

```dart
import 'package:flutter/material.dart';
import 'services/mail/mail_unified_manager.dart';
import 'services/security/explainability_service.dart';

class InboxScreen extends StatefulWidget {
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  late final MailUnifiedManager _mailManager;
  List<EmailMessage> _emails = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _mailManager = MailUnifiedManager.instance;
    _setupEmailStream();
    _startSync();
  }

  void _setupEmailStream() {
    // Listen for email updates in real-time
    _mailManager.getInboxStream().listen((emails) {
      setState(() => _emails = emails);
    });
  }

  Future<void> _startSync() async {
    setState(() => _isLoading = true);
    try {
      await _mailManager.fetchInbox(maxResults: 20);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching emails: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Inbox (${_emails.length} emails)'),
        subtitle: Text(_mailManager.getSyncStatus()),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _emails.length,
              itemBuilder: (context, index) {
                final email = _emails[index];
                return EmailListTile(email: email);
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _startSync,
        child: Icon(Icons.refresh),
      ),
    );
  }

  @override
  void dispose() {
    _mailManager.dispose();
    super.dispose();
  }
}
```

---

## Email List Item with Phishing Badge

```dart
import 'models/email_message.dart';
import 'services/security/phishing_scanner_service.dart';
import 'services/security/explainability_service.dart';

class EmailListTile extends StatelessWidget {
  final EmailMessage email;

  const EmailListTile({required this.email});

  @override
  Widget build(BuildContext context) {
    // Get scan result (stored in email or fetch from DB)
    final scanResult = _getScanResult(email);
    final isPhishing = scanResult?.isPhishing ?? false;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: isPhishing ? Colors.red : Colors.green,
        child: Text(email.from[0].toUpperCase()),
      ),
      title: Text(
        email.subject,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        email.snippet,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: isPhishing
          ? Tooltip(
              message: 'Phishing detected',
              child: Icon(Icons.warning, color: Colors.red),
            )
          : Icon(Icons.check_circle, color: Colors.green),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EmailDetailScreen(
              email: email,
              scanResult: scanResult,
            ),
          ),
        );
      },
    );
  }

  ScanResult? _getScanResult(EmailMessage email) {
    // TODO: Fetch from database using email.id
    return null;
  }
}
```

---

## Email Detail Screen with Full Explanation

```dart
import 'models/email_message.dart';
import 'services/security/phishing_scanner_service.dart';
import 'services/security/explainability_service.dart';

class EmailDetailScreen extends StatelessWidget {
  final EmailMessage email;
  final ScanResult? scanResult;

  const EmailDetailScreen({
    required this.email,
    this.scanResult,
  });

  @override
  Widget build(BuildContext context) {
    final isPhishing = scanResult?.isPhishing ?? false;
    final explainability = ExplainabilityService.instance;

    return Scaffold(
      appBar: AppBar(
        title: Text('Email Details'),
        backgroundColor: isPhishing ? Colors.red : Colors.green,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Phishing Warning (if detected)
            if (isPhishing) ...[
              Container(
                width: double.infinity,
                color: Colors.red[100],
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning, color: Colors.red, size: 24),
                        SizedBox(width: 8),
                        Text(
                          'PHISHING WARNING',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    if (scanResult != null) ...[
                      Text(
                        explainability.explainConfidence(
                          scanResult!.confidence,
                        ),
                        style: TextStyle(color: Colors.red[900]),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(),
            ],

            // Email Header
            Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    email.subject,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${email.fromName ?? email.from}',
                        style: TextStyle(fontSize: 14),
                      ),
                      Text(
                        _formatDate(email.date),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Divider(),

            // Full Explanation (if phishing detected)
            if (isPhishing && scanResult != null) ...[
              Padding(
                padding: EdgeInsets.all(16),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.red),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.red[50],
                  ),
                  padding: EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Why was this flagged?',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.red[900],
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        explainability.explainScanResult(
                          email,
                          scanResult!,
                        ),
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(),
            ],

            // Email Body
            Padding(
              padding: EdgeInsets.all(16),
              child: SelectableText(email.bodyPlain),
            ),

            // URLs (Highlighted if suspicious)
            if (email.urls.isNotEmpty) ...[
              Divider(),
              Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Links in this email:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 8),
                    for (final url in email.urls) ...[
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.symmetric(vertical: 4),
                        padding: EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: _isUrlSuspicious(url)
                                ? Colors.red
                                : Colors.green,
                          ),
                          borderRadius: BorderRadius.circular(4),
                          color: _isUrlSuspicious(url)
                              ? Colors.red[50]
                              : Colors.green[50],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              url,
                              style: TextStyle(
                                fontSize: 12,
                                color: _isUrlSuspicious(url)
                                    ? Colors.red
                                    : Colors.green,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_isUrlSuspicious(url)) ...[
                              SizedBox(height: 4),
                              Text(
                                '⚠️ Suspicious - Do not click',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Attachments
            if (email.attachments.isNotEmpty) ...[
              Divider(),
              Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attachments:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 8),
                    for (final attachment in email.attachments) ...[
                      ListTile(
                        leading: Icon(Icons.attachment),
                        title: Text(attachment.filename),
                        subtitle: Text(
                          '${(attachment.sizeBytes / 1024).toStringAsFixed(1)} KB',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Safe Zone Padding
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    // TODO: Use intl package for proper formatting
    return date.toString().substring(0, 10);
  }

  bool _isUrlSuspicious(String url) {
    // Check if URL should be highlighted
    return url.contains('bit.ly') ||
        url.contains('t.co') ||
        url.contains('.tk') ||
        url.contains('.ml') ||
        url.contains('.ga');
  }
}
```

---

## Provider Selector Screen

```dart
import 'package:flutter/material.dart';
import 'services/mail/mail_unified_manager.dart';
import 'services/auth/google_auth_service.dart';

class ProviderSelectorScreen extends StatefulWidget {
  @override
  State<ProviderSelectorScreen> createState() => _ProviderSelectorScreenState();
}

class _ProviderSelectorScreenState extends State<ProviderSelectorScreen> {
  final _googleAuth = GoogleAuthService.instance;
  MailProvider _currentProvider = MailProvider.unknown;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkCurrentProvider();
  }

  Future<void> _checkCurrentProvider() async {
    final manager = MailUnifiedManager.instance;
    final provider = await manager.detectProvider();
    setState(() => _currentProvider = provider);
  }

  Future<void> _authenticateGmail() async {
    setState(() => _isLoading = true);
    try {
      final success = await _googleAuth.authenticateUser();
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gmail authenticated successfully!')),
        );
        await _checkCurrentProvider();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _authenticateOutlook() async {
    // TODO: Implement when MSAL is ready
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Outlook support coming soon')),
    );
  }

  Future<void> _authenticateYahoo() async {
    // TODO: Implement when IMAP is ready
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Yahoo Mail support coming soon')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Select Email Provider')),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Current Provider Info
            if (_currentProvider != MailProvider.unknown) ...[
              Container(
                width: double.infinity,
                color: Colors.green[100],
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 32),
                    SizedBox(height: 8),
                    Text(
                      'Currently using: ${_currentProvider.toString().split('.').last.toUpperCase()}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Provider Buttons
            Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                children: [
                  _ProviderButton(
                    provider: 'Gmail',
                    icon: '📧',
                    onPressed: _isLoading ? null : _authenticateGmail,
                    isActive: _currentProvider == MailProvider.gmail,
                  ),
                  SizedBox(height: 12),
                  _ProviderButton(
                    provider: 'Outlook',
                    icon: '📮',
                    onPressed: _authenticateOutlook,
                    isActive: _currentProvider == MailProvider.outlook,
                    isComingSoon: true,
                  ),
                  SizedBox(height: 12),
                  _ProviderButton(
                    provider: 'Yahoo Mail',
                    icon: '💌',
                    onPressed: _authenticateYahoo,
                    isActive: _currentProvider == MailProvider.yahoo,
                    isComingSoon: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  final String provider;
  final String icon;
  final VoidCallback? onPressed;
  final bool isActive;
  final bool isComingSoon;

  const _ProviderButton({
    required this.provider,
    required this.icon,
    this.onPressed,
    this.isActive = false,
    this.isComingSoon = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 80,
      child: ElevatedButton(
        onPressed: isComingSoon ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: isActive ? Colors.blue[700] : Colors.blue,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: TextStyle(fontSize: 32)),
            Text(provider),
            if (isComingSoon)
              Text(
                'Coming Soon',
                style: TextStyle(fontSize: 10, color: Colors.grey),
              ),
            if (isActive)
              Text(
                'Active',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
```

---

## Testing the Phishing Scanner Locally

```dart
import 'models/email_message.dart';
import 'services/security/phishing_scanner_service.dart';
import 'services/security/explainability_service.dart';

Future<void> testPhishingScanner() async {
  // Create a test email
  final testEmail = EmailMessage(
    id: '123',
    provider: 'test',
    from: 'support@malicious.tk',
    subject: 'URGENT: Verify your account immediately!',
    bodyPlain: '''
Dear Customer,

Click here to verify your account: http://bit.ly/malicious
Please confirm your password and credit card information immediately.

Urgent action required!

Support Team
    ''',
    date: DateTime.now(),
    snippet: 'Verify your account...',
    urls: ['http://bit.ly/malicious', 'http://malicious.tk/verify'],
  );

  // Scan for phishing
  final scanner = PhishingScannerService.instance;
  final result = await scanner.scanEmail(testEmail);

  // Get explanation
  final explainability = ExplainabilityService.instance;
  final explanation = explainability.explainScanResult(testEmail, result);

  print('=== Phishing Scan Result ===');
  print('Is Phishing: ${result.isPhishing}');
  print('Confidence: ${(result.confidence * 100).toStringAsFixed(1)}%');
  print('Indicators: ${result.suspiciousIndicators.join(', ')}');
  print('');
  print('=== Explanation ===');
  print(explanation);
}
```

---

## Main App Entry Point

```dart
import 'package:flutter/material.dart';
import 'screens/provider_selector_screen.dart';
import 'screens/inbox_screen.dart';
import 'services/mail/mail_unified_manager.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Phishing Detector',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late MailProvider _currentProvider;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkProvider();
  }

  Future<void> _checkProvider() async {
    try {
      final manager = MailUnifiedManager.instance;
      final provider = await manager.detectProvider();
      setState(() {
        _currentProvider = provider;
        _isChecking = false;
      });
    } catch (e) {
      setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // If no provider authenticated, show selector
    if (_currentProvider == MailProvider.unknown) {
      return ProviderSelectorScreen();
    }

    // Otherwise show inbox
    return InboxScreen();
  }
}
```

---

## Next Steps

1. **Copy these screens into your app**
2. **Test Gmail authentication**
3. **Run phishing scanner on real emails**
4. **Implement UI polish and animations**
5. **Add Outlook and Yahoo support**

That's it! You now have a working multi-provider email system with on-device phishing detection.
