import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/report_entities.dart';
import '../providers/reports_providers.dart';
import '../widgets/report_period_selector.dart';
import '../widgets/report_row.dart';
import '../widgets/report_section_card.dart';

class MonthlyReportScreen extends ConsumerStatefulWidget {
  const MonthlyReportScreen({super.key});

  @override
  ConsumerState<MonthlyReportScreen> createState() =>
      _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends ConsumerState<MonthlyReportScreen> {
  DateTime? _selectedMonth;

  @override
  Widget build(BuildContext context) {
    final monthsAsync = ref.watch(reportMonthsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly report')),
      body: monthsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => AppErrorState(
          message:
              "We couldn't load this report. Check your connection and try again.",
          onRetry: () => ref.invalidate(reportMonthsProvider),
        ),
        data: (months) {
          if (months.isEmpty) {
            return const AppEmptyState(
              icon: Icons.calendar_month_outlined,
              title: 'No report periods',
              message: 'Reports will appear when the group has recorded data.',
            );
          }
          final month = _selectedMonth ?? months.last;
          final reportAsync = ref.watch(monthlyReportProvider(month));
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(monthlyReportProvider(month));
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPadding,
              children: [
                ReportPeriodSelector(
                  value: month,
                  periods: months,
                  onChanged: (value) => setState(() => _selectedMonth = value),
                ),
                const SizedBox(height: AppSpacing.s12),
                reportAsync.when(
                  loading: () => const _ReportLoading(),
                  error: (_, _) => AppErrorState(
                    message:
                        "We couldn't load this report. Check your connection and try again.",
                    onRetry: () => ref.invalidate(monthlyReportProvider(month)),
                  ),
                  data: (report) => _MonthlyContent(report: report),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MonthlyContent extends StatelessWidget {
  final MonthlyReport report;

  const _MonthlyContent({required this.report});

  String _outflow(Money value) => Money.paisa(-value.paisa).formatted;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportSectionCard(
          title: 'Balance',
          children: [
            ReportRow(
              label: 'Opening balance',
              value: report.opening.formatted,
            ),
            ReportRow(
              label: 'Contributions',
              value: report.contributions.formattedSigned,
            ),
            ReportRow(
              label: 'Interest',
              value: report.interest.formattedSigned,
            ),
            ReportRow(label: 'Expenses', value: _outflow(report.expenses)),
            ReportRow(
              label: 'Withdrawals',
              value: _outflow(report.withdrawals),
            ),
            ReportRow(
              label: 'Closing balance',
              value: report.closing.formatted,
              emphasize: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        ReportSectionCard(
          title: 'Contributions',
          children: [
            ReportRow(label: 'Expected', value: report.expectedTotal.formatted),
            ReportRow(label: 'Verified', value: report.contributions.formatted),
            ReportRow(
              label: 'Pending',
              value: report.pending.formatted,
              note: report.pending.isZero
                  ? null
                  : Text('Not included in verified balance', style: muted),
            ),
            ReportRow(
              label: 'Outstanding',
              value: report.outstanding.formatted,
            ),
            ReportRow(
              label: 'Members verified',
              value: '${report.verifiedCount} of ${report.obligatedCount}',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        Text(
          'Balances come from verified entries only. Compare them with your bank statement in Bank reconciliation.',
          style: muted,
        ),
      ],
    );
  }
}

class _ReportLoading extends StatelessWidget {
  const _ReportLoading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.s32),
    child: Center(child: CircularProgressIndicator()),
  );
}
