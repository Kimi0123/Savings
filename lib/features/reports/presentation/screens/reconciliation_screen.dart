import 'package:flutter/material.dart';

/// Bank reconciliation history and entry point.
class ReconciliationScreen extends StatelessWidget {
  const ReconciliationScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bank reconciliation')),
    body: const Center(child: Text('Bank reconciliation')),
  );
}
