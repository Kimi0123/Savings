import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../shared/utils/calendar_date_utils.dart';
import '../../domain/entities/upcoming_deadline.dart';

/// Card presenting approaching contribution deadlines for the group.
class UpcomingDeadlinesCard extends ConsumerWidget {
  /// The list of upcoming deadlines to display.
  final List<UpcomingDeadline> deadlines;

  /// Optional pinned reference date for testing without a ProviderScope.
  final DateTime? today;

  /// Creates a const [UpcomingDeadlinesCard].
  const UpcomingDeadlinesCard({super.key, required this.deadlines, this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final now = today ?? ref.watch(clockProvider)();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Upcoming deadlines', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s12),
            if (deadlines.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                child: Text(
                  'No upcoming deadlines',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (int i = 0; i < deadlines.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _DeadlineRow(
                  deadline: deadlines[i],
                  now: now,
                  semantic: semantic,
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _DeadlineRow extends StatelessWidget {
  final UpcomingDeadline deadline;
  final DateTime now;
  final AppSemanticColors semantic;

  const _DeadlineRow({
    required this.deadline,
    required this.now,
    required this.semantic,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final daysUntilDue = CalendarDateUtils.daysBetween(now, deadline.dueDate);
    final relativeDue = CalendarDateUtils.relativeDueLabel(daysUntilDue);
    final isOverdue = daysUntilDue < 0;

    final String outstandingText = deadline.outstandingMemberCount == 0
        ? 'All paid'
        : '${deadline.outstandingMemberCount} outstanding';

    final dateFormatted = DateFormat('d MMM y').format(deadline.dueDate);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackTrailing = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    final outstandingWidget = Text(
      outstandingText,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Row(
          crossAxisAlignment: stackTrailing
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: AppSpacing.iconAvatarRadius,
              backgroundColor: theme.colorScheme.surfaceContainer,
              child: Icon(
                LucideIcons.calendar,
                size: AppSpacing.iconAvatarRadius,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    deadline.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '$dateFormatted · '),
                        TextSpan(
                          text: relativeDue,
                          style: TextStyle(
                            color: isOverdue
                                ? semantic.error
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: isOverdue
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (stackTrailing) ...[
                    const SizedBox(height: AppSpacing.s4),
                    outstandingWidget,
                  ],
                ],
              ),
            ),
            if (!stackTrailing) ...[
              const SizedBox(width: AppSpacing.s8),
              outstandingWidget,
            ],
          ],
        ),
      ),
    );
  }
}
