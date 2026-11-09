import 'package:flutter/material.dart';

/// Screen for recording a verified interest or expense entry.
class RecordTransactionScreen extends StatelessWidget {
  /// Creates the record transaction screen.
  const RecordTransactionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record transaction')),
      body: const Center(child: Text('Record transaction')),
    );
  }
}
