import 'package:flutter/material.dart';

// Stub for non-web platforms
class WebAuthHandler extends StatelessWidget {
  final Future<void> Function(String email) onSuccess;
  
  const WebAuthHandler({super.key, required this.onSuccess});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text("Web Auth not supported on this platform."),
      ),
    );
  }
}
