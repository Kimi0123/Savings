import 'package:flutter/material.dart';

import '../../../../shared/enums/activity_kind.dart';

/// Expense or withdrawal report.
class OutflowReportScreen extends StatelessWidget {
  final ActivityKind kind;

  const OutflowReportScreen({super.key, required this.kind});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        kind == ActivityKind.expense ? 'Expense report' : 'Withdrawal report',
      ),
    ),
    body: Center(
      child: Text(
        kind == ActivityKind.expense ? 'Expense report' : 'Withdrawal report',
      ),
    ),
  );
}
