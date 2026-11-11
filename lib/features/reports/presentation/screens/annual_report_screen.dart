import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/report_entities.dart';
import '../providers/reports_providers.dart';
import '../widgets/report_period_selector.dart';
import '../widgets/report_row.dart';
import '../widgets/report_section_card.dart';

/// Formats the tooltip text for an [AnnualMonthRow].
String annualChartTooltipText(AnnualMonthRow row) {
  final monthLabel = DateFormat('MMMM y').format(row.month);
  return '$monthLabel\n${row.closing.formatted}';
}

List<BarChartGroupData> _annualBars(List<AnnualMonthRow> rows, Color color) => [
  for (var index = 0; index < rows.length; index++)
    BarChartGroupData(
      x: index,
      barRods: [
        BarChartRodData(
          // Display-only conversion; report math remains integer paisa.
          toY: rows[index].closing.paisa / 100.0,
          color: color,
          width: AppSpacing.chartBarWidth,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(AppSpacing.chartBarRadius),
            topRight: Radius.circular(AppSpacing.chartBarRadius),
          ),
        ),
      ],
    ),
];

/// Computes chart headroom with integer paisa math before display conversion.
double _annualMaxY(List<AnnualMonthRow> rows) {
  final maxPaisa = rows.fold<int>(
    0,
    (max, row) => row.closing.paisa > max ? row.closing.paisa : max,
  );
  if (maxPaisa == 0) return 1;
  final headroom = (maxPaisa * 15 + 99) ~/ 100;
  return (maxPaisa + headroom) / 100.0;
}

class AnnualReportScreen extends ConsumerStatefulWidget {
  const AnnualReportScreen({super.key});

  @override
  ConsumerState<AnnualReportScreen> createState() => _AnnualReportScreenState();
}

class _AnnualReportScreenState extends ConsumerState<AnnualReportScreen> {
  DateTime? _selectedYear;

  @override
  Widget build(BuildContext context) {
    final yearsAsync = ref.watch(reportYearsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Annual savings')),
      body: yearsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => AppErrorState(
          message:
              "We couldn't load this report. Check your connection and try again.",
          onRetry: () => ref.invalidate(reportYearsProvider),
        ),
        data: (years) {
          if (years.isEmpty) {
            return const AppEmptyState(
              icon: Icons.insights_outlined,
              title: 'No data for this year',
              message: 'Annual savings will appear when data is recorded.',
            );
          }
          final year = _selectedYear ?? years.last;
          final reportAsync = ref.watch(annualReportProvider(year));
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
                  onRetry: () => ref.invalidate(annualReportProvider(year)),
                ),
                data: (report) => _AnnualContent(report: report),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AnnualContent extends StatelessWidget {
  final AnnualReport report;

  const _AnnualContent({required this.report});

  String _outflow(Money value) => Money.paisa(-value.paisa).formatted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final animDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 500);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportSectionCard(
          title: '${report.year} summary',
          children: [
            ReportRow(
              label: 'Contributions',
              value: report.contributions.formatted,
            ),
            ReportRow(label: 'Interest', value: report.interest.formatted),
            ReportRow(label: 'Expenses', value: _outflow(report.expenses)),
            ReportRow(
              label: 'Withdrawals',
              value: _outflow(report.withdrawals),
            ),
            ReportRow(label: 'Net', value: report.net.formattedSigned),
            ReportRow(
              label: 'Closing',
              value: report.closing.formatted,
              emphasize: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Closing balance by month',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s12),
                if (report.months.isEmpty)
                  const Text('No data for this year')
                else
                  Semantics(
                    label: [
                      'Closing balance by month',
                      for (final row in report.months)
                        '${DateFormat('MMMM').format(row.month)} ${row.closing.formatted}',
                    ].join(', '),
                    excludeSemantics: true,
                    child: SizedBox(
                      height: AppSpacing.chartHeight,
                      child: BarChart(
                        BarChartData(
                          maxY: _annualMaxY(report.months),
                          barGroups: _annualBars(
                            report.months,
                            semantic.brandText,
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: const FlTitlesData(
                            leftTitles: AxisTitles(),
                            rightTitles: AxisTitles(),
                            topTitles: AxisTitles(),
                            bottomTitles: AxisTitles(),
                          ),
                          barTouchData: BarTouchData(
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipColor: (_) =>
                                  theme.colorScheme.inverseSurface,
                              fitInsideHorizontally: true,
                              fitInsideVertically: true,
                              getTooltipItem:
                                  (group, groupIndex, rod, rodIndex) {
                                    final idx = group.x;
                                    if (idx < 0 ||
                                        idx >= report.months.length) {
                                      return null;
                                    }
                                    return BarTooltipItem(
                                      annualChartTooltipText(
                                        report.months[idx],
                                      ),
                                      theme.textTheme.labelMedium?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onInverseSurface,
                                            fontWeight: FontWeight.w600,
                                          ) ??
                                          TextStyle(
                                            color: theme
                                                .colorScheme
                                                .onInverseSurface,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    );
                                  },
                            ),
                          ),
                        ),
                        duration: animDuration,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Month')),
                DataColumn(label: Text('Contributions')),
                DataColumn(label: Text('Interest')),
                DataColumn(label: Text('Out')),
                DataColumn(label: Text('Net')),
                DataColumn(label: Text('Closing')),
              ],
              rows: [
                for (final row in report.months)
                  DataRow(
                    cells: [
                      DataCell(Text(DateFormat('MMM').format(row.month))),
                      DataCell(Text(row.contributions.formatted)),
                      DataCell(Text(row.interest.formatted)),
                      DataCell(Text(_outflow(row.expenses))),
                      DataCell(Text(row.net.formattedSigned)),
                      DataCell(Text(row.closing.formatted)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
