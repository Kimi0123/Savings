import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../shared/utils/calendar_date_utils.dart';
import '../../domain/entities/dashboard_summary.dart';

/// Card showing monthly contribution progress, member verification ratio,
/// and target due date timeline.
class ContributionProgressCard extends ConsumerWidget {
  /// The current dashboard summary data.
  final DashboardSummary summary;

  /// Creates a const [ContributionProgressCard].
  const ContributionProgressCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final now = ref.watch(clockProvider)();
    final daysUntilDue = CalendarDateUtils.daysBetween(now, summary.dueDate);

    final String relativeDue;
    if (daysUntilDue == 0) {
      relativeDue = 'Due today';
    } else if (daysUntilDue > 0) {
      relativeDue =
          'Due in $daysUntilDue ${daysUntilDue == 1 ? 'day' : 'days'}';
    } else {
      final overdueDays = -daysUntilDue;
      relativeDue = '$overdueDays ${overdueDays == 1 ? 'day' : 'days'} overdue';
    }

    final double progress = summary.monthlyTarget.paisa > 0
        ? (summary.verifiedThisPeriod.paisa / summary.monthlyTarget.paisa)
              .clamp(0.0, 1.0)
        : 0.0;

    final periodTitle =
        '${DateFormat('MMMM y').format(summary.periodStart)} contributions';
    final progressAmountText =
        '${summary.verifiedThisPeriod.formatted} of ${summary.monthlyTarget.formatted}';
    final membersVerifiedText =
        '${summary.verifiedMemberCount} of ${summary.totalMemberCount} members verified';
    final dueDateText =
        'Due ${DateFormat('d MMM y').format(summary.dueDate)} · $relativeDue';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(periodTitle, style: theme.textTheme.titleMedium),
                ),
                if (summary.remainingToTarget.paisa > 0)
                  Text(
                    '${summary.remainingToTarget.formatted} to go',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.brandText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Text(
              progressAmountText,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: AppSpacing.progressBarHeight,
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Text(
              membersVerifiedText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              dueDateText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
