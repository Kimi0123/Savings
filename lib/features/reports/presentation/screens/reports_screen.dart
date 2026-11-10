import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';

/// Entry point for the group's financial and reconciliation reports.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: const [
          _ReportCard(
            title: 'Monthly report',
            description: 'Balance and contribution progress by month.',
            icon: Icons.calendar_month_outlined,
            path: RouteNames.reportMonthlyPath,
          ),
          _ReportCard(
            title: 'Member-wise report',
            description: 'Contribution status for every member.',
            icon: Icons.groups_outlined,
            path: RouteNames.reportMembersPath,
          ),
          _ReportCard(
            title: 'Annual savings',
            description: 'Yearly totals and closing balance history.',
            icon: Icons.insights_outlined,
            path: RouteNames.reportAnnualPath,
          ),
          _ReportCard(
            title: 'Expense report',
            description: 'Expenses recorded from the group balance.',
            icon: Icons.receipt_long_outlined,
            path: RouteNames.reportExpensesPath,
          ),
          _ReportCard(
            title: 'Withdrawal report',
            description: 'Withdrawals recorded from the group balance.',
            icon: Icons.payments_outlined,
            path: RouteNames.reportWithdrawalsPath,
          ),
          _ReportCard(
            title: 'Bank reconciliation',
            description: 'Compare the app balance with a statement.',
            icon: Icons.account_balance_outlined,
            path: RouteNames.reconciliationPath,
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final String path;

  const _ReportCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.path,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: Card(
        margin: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(description),
          trailing: const Icon(Icons.chevron_right),
          minTileHeight: AppSpacing.minTapTarget,
          onTap: () => context.push(path),
        ),
      ),
    );
  }
}
