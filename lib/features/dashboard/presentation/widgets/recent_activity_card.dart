import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/activity_item.dart';

/// Card displaying the most recent transactions and activity entries.
class RecentActivityCard extends StatelessWidget {
  /// The list of recent activity entries to display.
  final List<ActivityItem> items;

  /// Creates a const [RecentActivityCard].
  const RecentActivityCard({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
                  child: Text(
                    'Recent activity',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => context.go(RouteNames.activityPath),
                  child: const Text('See all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                child: Text(
                  'No activity yet',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _ActivityRow(item: items[i]),
              ],
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final ActivityItem item;

  const _ActivityRow({required this.item});

  static IconData _iconForKind(ActivityKind kind) {
    switch (kind) {
      case ActivityKind.contribution:
        return LucideIcons.arrowDownLeft;
      case ActivityKind.interest:
        return LucideIcons.landmark;
      case ActivityKind.expense:
        return LucideIcons.receipt;
      case ActivityKind.withdrawal:
        return LucideIcons.arrowUpRight;
    }
  }

  static String _semanticsLabel(ActivityItem item) {
    final dateStr = DateFormat('d MMMM').format(item.occurredAt);
    final String amountStr;
    if (item.signedAmount.isNegative) {
      amountStr = 'minus ${item.amount.formatted}';
    } else if (item.signedAmount.isZero) {
      amountStr = item.amount.formatted;
    } else {
      amountStr = 'plus ${item.amount.formatted}';
    }
    final statusPart = item.status != PaymentStatus.verified
        ? ', ${item.status.label.toLowerCase()}'
        : '';
    return '${item.title}, $dateStr, $amountStr$statusPart';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = _iconForKind(item.kind);

    return Semantics(
      label: _semanticsLabel(item),
      container: true,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: AppSpacing.iconAvatarRadius,
                backgroundColor: theme.colorScheme.surfaceContainer,
                child: Icon(
                  icon,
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
                      item.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      DateFormat('d MMM').format(item.occurredAt),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.activityAmountMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.signedAmount.formattedSigned,
                      style: AppTypography.amount(
                        color: theme.colorScheme.onSurface,
                        fontSize: AppTypography.amountSmallSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (item.status != PaymentStatus.verified) ...[
                      const SizedBox(height: AppSpacing.s4),
                      AppStatusChip(status: item.status),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
