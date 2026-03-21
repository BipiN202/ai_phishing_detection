import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

/// Google OAuth screen using WebView
/// Handles the OAuth 2.0 flow for Gmail integration
class GoogleOAuthScreen extends StatefulWidget {
  const GoogleOAuthScreen({super.key});

  @override
  State<GoogleOAuthScreen> createState() => _GoogleOAuthScreenState();
}

class _GoogleOAuthScreenState extends State<GoogleOAuthScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  void _initializeWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'AuthChannel',
        onMessageReceived: (JavaScriptMessage message) {
          final parts = message.message.split('|||');
          if (parts.length >= 2) {
            final status = parts[0];
            final email = parts[1];
            if (status == 'success') {
              _triggerSyncAndNavigate(email);
            } else {
              _showErrorDialog('Authentication failed: $email');
            }
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() => _isLoading = true);

            // Fallback URL Check (in case JS injection fails or is slow)
            if (url.startsWith('http://localhost:3000/auth/google/result')) {
              final uri        = Uri.parse(url);
              final authStatus = uri.queryParameters['auth'];
              final email      = uri.queryParameters['email'] ?? '';

              if (authStatus == 'success') {
                _triggerSyncAndNavigate(email);
              } else if (authStatus == 'failed') {
                final reason = uri.queryParameters['reason'] ?? 'unknown';
                _showErrorDialog('Authentication failed: $reason. Please try again.');
              }
            }
          },
          onPageFinished: (String url) {
            setState(() => _isLoading = false);
            
            // Inject JS to automatically click "continue" or send status back
            if (url.startsWith('http://localhost:3000/auth/google/result')) {
               _controller.runJavaScript('''
                 const params = new URLSearchParams(window.location.search);
                 const auth = params.get('auth');
                 const email = params.get('email') || params.get('reason') || 'unknown';
                 AuthChannel.postMessage(auth + "|||" + email);
               ''');
            }
          },
          onWebResourceError: (WebResourceError error) {
            _showErrorDialog('Failed to load page: ${error.description}');
          },
        ),
      )
      ..loadRequest(Uri.parse('http://localhost:3000/auth/google'));
  }

  Future<void> _triggerSyncAndNavigate(String email) async {
    setState(() => _isLoading = true);
    try {
      // Trigger server-side Gmail sync so emails are ready immediately
      final uri = Uri.parse(
          'http://localhost:3000/api/gmail/sync');
      await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: '{"email":"$email","maxResults":30}',
      );
    } catch (_) {
      // Sync failure is non-fatal; emails will pull on next app open
    }
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/dashboard', (route) => false);
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Authentication Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(); // Go back to provider selection
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign in with Google'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}
