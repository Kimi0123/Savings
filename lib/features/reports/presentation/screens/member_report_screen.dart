import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../../members/presentation/widgets/member_avatar.dart';
import '../providers/reports_providers.dart';
import '../widgets/report_period_selector.dart';
import '../widgets/report_section_card.dart';

/// Member-wise contribution report.
class MemberReportScreen extends ConsumerStatefulWidget {
  const MemberReportScreen({super.key});

  @override
  ConsumerState<MemberReportScreen> createState() => _MemberReportScreenState();
}

class _MemberReportScreenState extends ConsumerState<MemberReportScreen> {
  DateTime? _selectedMonth;

  @override
  Widget build(BuildContext context) {
    final monthsAsync = ref.watch(reportMonthsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Member-wise report')),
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
              icon: Icons.groups_outlined,
              title: 'No members to report',
              message: 'Member contribution data will appear here.',
            );
          }
          final month = _selectedMonth ?? months.last;
          final reportAsync = ref.watch(memberReportProvider(month));
          return ListView(
            padding: AppSpacing.screenPadding,
            children: [
              ReportPeriodSelector(
                value: month,
                periods: months,
                onChanged: (value) => setState(() => _selectedMonth = value),
              ),
              const SizedBox(height: AppSpacing.s12),
              reportAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => AppErrorState(
                  message:
                      "We couldn't load this report. Check your connection and try again.",
                  onRetry: () => ref.invalidate(memberReportProvider(month)),
                ),
                data: (report) => ReportSectionCard(
                  title: 'Members',
                  children: [
                    for (final row in report.rows) ...[
                      Semantics(
                        container: true,
                        label:
                            '${row.name}, expected ${row.expected.formatted}, verified ${row.verified.formatted}, pending ${row.pending.formatted}, outstanding ${row.outstanding.formatted}, ${row.status.label}',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.s8,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MemberAvatar(name: row.name),
                              const SizedBox(width: AppSpacing.s8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: AppSpacing.s8,
                                      children: [
                                        Text(row.name),
                                        AppStatusChip(status: row.status),
                                      ],
                                    ),
                                    Text(
                                      'Expected ${row.expected.formatted} · Verified ${row.verified.formatted}',
                                      softWrap: true,
                                    ),
                                    Text(
                                      'Pending ${row.pending.formatted} · Outstanding ${row.outstanding.formatted}',
                                      softWrap: true,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: AppSpacing.dividerHeight),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s8),
                      child: Text(
                        'Totals: Expected ${report.expectedTotal.formatted} · Verified ${report.verifiedTotal.formatted} · Pending ${report.pendingTotal.formatted} · Outstanding ${report.outstandingTotal.formatted}',
                        softWrap: true,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
