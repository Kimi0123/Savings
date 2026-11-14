import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/report_entities.dart';
import '../providers/reports_providers.dart';
import '../widgets/report_period_selector.dart';
import '../widgets/report_row.dart';
import '../widgets/report_section_card.dart';

class OutflowReportScreen extends ConsumerStatefulWidget {
  final ActivityKind kind;

  const OutflowReportScreen({super.key, required this.kind});

  @override
  ConsumerState<OutflowReportScreen> createState() =>
      _OutflowReportScreenState();
}

class _OutflowReportScreenState extends ConsumerState<OutflowReportScreen> {
  DateTime? _selectedYear;

  @override
  Widget build(BuildContext context) {
    final yearsAsync = ref.watch(reportYearsProvider);
    final title = widget.kind == ActivityKind.expense
        ? 'Expense report'
        : 'Withdrawal report';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: yearsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => AppErrorState(
          message:
              "We couldn't load this report. Check your connection and try again.",
          onRetry: () => ref.invalidate(reportYearsProvider),
        ),
        data: (years) {
          if (years.isEmpty) {
            return _empty();
          }
          final year = _selectedYear ?? years.last;
          final reportAsync = ref.watch(
            outflowReportProvider((year: year.year, kind: widget.kind)),
          );
          return ListView(
            padding: AppSpacing.screenPadding,
            children: [
              ReportPeriodSelector(
                value: year,
                periods: years,
                yearMode: true,
                onChanged: (value) => setState(() => _selectedYear = value),
              ),
              const SizedBox(height: AppSpacing.s12),
              reportAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => AppErrorState(
                  message:
                      "We couldn't load this report. Check your connection and try again.",
                  onRetry: () => ref.invalidate(
                    outflowReportProvider((year: year.year, kind: widget.kind)),
                  ),
                ),
                data: (report) => report.rows.isEmpty
                    ? _empty()
                    : _OutflowContent(report: report),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _empty() => AppEmptyState(
    icon: widget.kind == ActivityKind.expense
        ? Icons.receipt_long_outlined
        : Icons.payments_outlined,
    title: widget.kind == ActivityKind.expense
        ? 'No expenses recorded'
        : 'No withdrawals recorded',
    message: 'Recorded entries will appear here.',
  );
}

class _OutflowContent extends StatelessWidget {
  final OutflowReport report;

  const _OutflowContent({required this.report});

  @override
  Widget build(BuildContext context) {
    final groups = <DateTime, List<OutflowRow>>{};
    for (final row in report.rows) {
      final month = DateTime(row.date.year, row.date.month);
      (groups[month] ??= []).add(row);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportSectionCard(
          title: 'Total',
          children: [
            ReportRow(label: 'Net outflow', value: report.total.formatted),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        for (final entry in groups.entries) ...[
          Text(
            DateFormat('MMMM y').format(entry.key),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s4),
          for (final row in entry.value)
            Card(
              child: ListTile(
                minTileHeight: AppSpacing.minTapTarget,
                title: Text(row.title),
                subtitle: Text(
                  '${DateFormat('d MMM y').format(row.date)}${row.isReversal ? ' · Reversal' : ''}${row.isReversed ? ' · Reversed' : ''}',
                ),
                trailing: Text(
                  '-${row.amount.formatted}',
                  textAlign: TextAlign.end,
                ),
                onTap: () =>
                    context.push(RouteNames.activityDetailPath(row.id)),
              ),
            ),
        ],
      ],
    );
  }
}
