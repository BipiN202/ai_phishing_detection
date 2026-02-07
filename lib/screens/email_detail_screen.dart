import 'package:flutter/material.dart';

class EmailDetailScreen extends StatelessWidget {
  const EmailDetailScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // TODO: accept arguments (InferenceResult) and display details
    return Scaffold(
      appBar: AppBar(title: const Text('Email Detail')),
      body: const Padding(
        padding: EdgeInsets.all(16.0),
        child: Text('Email detail, confidence and highlighted text will appear here.'),
      ),
    );
  }
}
