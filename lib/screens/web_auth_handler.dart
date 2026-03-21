import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'dart:html' as html;
import 'dart:js' as js;
import 'dart:async';
import 'dart:convert';

/// Helper widget to handle the web popup sign in
class WebAuthHandler extends StatefulWidget {
  final Future<void> Function(String email) onSuccess;
  
  const WebAuthHandler({super.key, required this.onSuccess});

  @override
  State<WebAuthHandler> createState() => _WebAuthHandlerState();
}

class _WebAuthHandlerState extends State<WebAuthHandler> {
  html.WindowBase? _popupWindow;
  Timer? _pollingTimer;
  bool _successHandled = false;
  
  @override
  void initState() {
    super.initState();
    _listenForMessages();
    _openSignInPopup();
    _startPolling();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    // Poll every 2 seconds after 3 seconds offset
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted || _successHandled) return;
      _pollingTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
         if (_successHandled) {
           timer.cancel();
           return;
         }
         
         // Poll backend status if popup might have been closed or if message was dropped
         await _checkAuthStatus();
         
         if (_popupWindow != null) {
           try {
             if (_popupWindow!.closed == true) {
               // Also check if popup is closed, just to make sure
             }
           } catch (e) {
             print('Error checking popup closed status: $e');
           }
         }
      });
    });
  }

  Future<void> _checkAuthStatus() async {
    try {
      final request = await html.HttpRequest.request(
        'http://localhost:3000/auth/google/status',
        method: 'GET',
        withCredentials: true,
      );
      
      if (request.status == 200) {
        final Map<String, dynamic> data = json.decode(request.responseText ?? '{}');
        if (data['authenticated'] == true && data['email'] != null) {
          if (!_successHandled) {
            _successHandled = true;
            _pollingTimer?.cancel();
            if (_popupWindow != null) {
              try {
                _popupWindow!.close();
              } catch (e) {
                print('Error closing popup from polling: $e');
              }
            }
            widget.onSuccess(data['email']);
          }
        }
      }
    } catch (e) {
      print('Polling error: $e');
    }
  }

  void _listenForMessages() {
    html.window.onMessage.listen((html.MessageEvent event) {
      // Allow messages from any localhost port or specific domain
      if (!event.origin.startsWith('http://localhost') && 
          !event.origin.startsWith('https://localhost') &&
          !event.origin.startsWith('http://127.0.0.1')) {
        print('Ignoring message from origin: ${event.origin}');
        return;
      }
      
      final data = event.data;
      if (data is String) {
        final parts = data.split('|||');
        if (parts.length >= 2) {
          final status = parts[0];
          final email = parts[1];
          
          if (_popupWindow != null) {
            try {
              _popupWindow!.close();
            } catch (e) {
              print('Error closing popup from message handler: $e');
            }
          }

          if (status == 'success') {
            if (!_successHandled) {
              _successHandled = true;
              _pollingTimer?.cancel();
              widget.onSuccess(email);
            }
          } else {
             _showErrorDialog('Authentication failed: $email');
          }
        }
      }
    });
  }

  Future<void> _openSignInPopup() async {
    final url = 'http://localhost:3000/auth/google';
    _popupWindow = html.window.open(url, "GoogleSignIn", "width=500,height=600");
  }

  void _showErrorDialog(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Authentication Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(); // Go back
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 24),
            Text("Waiting for sign-in to complete in popup..."),
          ],
        ),
      ),
    );
  }
}
