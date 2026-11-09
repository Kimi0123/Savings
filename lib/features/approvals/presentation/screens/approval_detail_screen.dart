import 'package:flutter/material.dart';

class ApprovalDetailScreen extends StatelessWidget {
  final String requestId;

  const ApprovalDetailScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Request')),
    body: const SizedBox.shrink(),
  );
}
