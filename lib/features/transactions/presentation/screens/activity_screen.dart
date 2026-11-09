import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/activity_kind_icon.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../../shared/enums/group_role.dart';
import '../../domain/entities/activity_filter.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/transaction_queries.dart';
import '../providers/transactions_providers.dart';

/// Screen presenting the full transaction activity ledger with filtering capabilities.
class ActivityScreen extends ConsumerWidget {
  /// Creates a const [ActivityScreen].
  const ActivityScreen({super.key});

  Future<void> _handleRefresh(WidgetRef ref) async {
    ref.invalidate(transactionsProvider);
    try {
      await ref.read(transactionsProvider.future);
    } catch (_) {
      // AsyncValue.when presents caught failures cleanly.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final filter = ref.watch(activityFilterProvider);
    final profileAsync = ref.watch(profileProvider);
    final canRecord = profileAsync.when(
      data: (profile) => profile.roles.contains(GroupRole.treasurer),
      loading: () => false,
      error: (error, stack) => false,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      floatingActionButton: canRecord
          ? Semantics(
              button: true,
              label: 'Record transaction',
              child: FloatingActionButton.extended(
                onPressed: () => context.push(RouteNames.recordTransactionPath),
                icon: const Icon(LucideIcons.plus),
                label: const Text('Record'),
                tooltip: 'Record transaction',
              ),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(ref),
        child: transactionsAsync.when(
          loading: () => const _ActivitySkeleton(),
          error: (error, stack) => LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - AppSpacing.s32,
                  ),
                  child: Center(
                    child: AppErrorState(
                      message:
                          "We couldn't load your group's activity. Check your connection and try again.",
                      onRetry: () => ref.invalidate(transactionsProvider),
                    ),
                  ),
                ),
              );
            },
          ),
          data: (allTransactions) {
            if (allTransactions.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: AppSpacing.s64),
                  AppEmptyState(
                    icon: LucideIcons.activity,
                    title: 'No activity yet',
                    message: 'Contributions and transactions will appear here.',
                  ),
                ],
              );
            }

            final filteredItems = applyActivityFilter(allTransactions, filter);
            final monthGroups = groupByMonth(filteredItems);

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPadding,
              children: [
                _FilterBar(filter: filter),
                const SizedBox(height: AppSpacing.s12),
                _ResultsCountHeader(
                  count: filteredItems.length,
                  filterIsActive: filter.isActive,
                  onClearFilters: () =>
                      ref.read(activityFilterProvider.notifier).clear(),
                ),
                const SizedBox(height: AppSpacing.s8),
                if (filteredItems.isEmpty) ...[
                  const SizedBox(height: AppSpacing.s32),
                  AppEmptyState(
                    icon: LucideIcons.filterX,
                    title: 'No transactions match these filters',
                    message:
                        'Try adjusting or clearing your filters to see transactions.',
                    action: TextButton(
                      onPressed: () =>
                          ref.read(activityFilterProvider.notifier).clear(),
                      child: const Text('Clear filters'),
                    ),
                  ),
                ] else ...[
                  for (final group in monthGroups) ...[
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.s16,
                        bottom: AppSpacing.s8,
                      ),
                      child: Text(
                        DateFormat('MMMM y').format(group.month),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Card(
                      child: Column(
                        children: [
                          for (int i = 0; i < group.items.length; i++) ...[
                            if (i > 0)
                              const Divider(height: AppSpacing.dividerHeight),
                            _TransactionRow(item: group.items[i]),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.s64),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FilterBar extends ConsumerWidget {
  final ActivityFilter filter;

  const _FilterBar({required this.filter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(activityFilterProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kind Filters
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildChip(
                label: 'All',
                semanticLabel: 'Filter by kind: All',
                selected: filter.kind == null,
                onSelected: (_) => notifier.setKind(null),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Contributions',
                semanticLabel: 'Filter by kind: Contributions',
                selected: filter.kind == ActivityKind.contribution,
                onSelected: (selected) => notifier.setKind(
                  selected ? ActivityKind.contribution : null,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Interest',
                semanticLabel: 'Filter by kind: Interest',
                selected: filter.kind == ActivityKind.interest,
                onSelected: (selected) =>
                    notifier.setKind(selected ? ActivityKind.interest : null),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Expenses',
                semanticLabel: 'Filter by kind: Expenses',
                selected: filter.kind == ActivityKind.expense,
                onSelected: (selected) =>
                    notifier.setKind(selected ? ActivityKind.expense : null),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Withdrawals',
                semanticLabel: 'Filter by kind: Withdrawals',
                selected: filter.kind == ActivityKind.withdrawal,
                onSelected: (selected) =>
                    notifier.setKind(selected ? ActivityKind.withdrawal : null),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        // Status Filters
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildChip(
                label: 'All',
                semanticLabel: 'Filter by status: All',
                selected: filter.status == null,
                onSelected: (_) => notifier.setStatus(null),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Verified',
                semanticLabel: 'Filter by status: Verified',
                selected: filter.status == PaymentStatus.verified,
                onSelected: (selected) => notifier.setStatus(
                  selected ? PaymentStatus.verified : null,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Pending',
                semanticLabel: 'Filter by status: Pending',
                selected: filter.status == PaymentStatus.pendingVerification,
                onSelected: (selected) => notifier.setStatus(
                  selected ? PaymentStatus.pendingVerification : null,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              _buildChip(
                label: 'Rejected',
                semanticLabel: 'Filter by status: Rejected',
                selected: filter.status == PaymentStatus.rejected,
                onSelected: (selected) => notifier.setStatus(
                  selected ? PaymentStatus.rejected : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChip({
    required String label,
    required String semanticLabel,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Center(
        child: FilterChip(
          label: Text(label),
          tooltip: semanticLabel,
          selected: selected,
          showCheckmark: true,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: onSelected,
        ),
      ),
    );
  }
}

class _ResultsCountHeader extends StatelessWidget {
  final int count;
  final bool filterIsActive;
  final VoidCallback onClearFilters;

  const _ResultsCountHeader({
    required this.count,
    required this.filterIsActive,
    required this.onClearFilters,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;
    final countText = count == 1 ? '1 transaction' : '$count transactions';

    final text = Semantics(
      liveRegion: true,
      child: Text(
        countText,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    if (!filterIsActive) {
      return text;
    }

    if (isLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          const SizedBox(height: AppSpacing.s4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onClearFilters,
              child: const Text('Clear filters'),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: text),
        TextButton(
          onPressed: onClearFilters,
          child: const Text('Clear filters'),
        ),
      ],
    );
  }
}

class _TransactionRow extends StatelessWidget {
  final TransactionRecord item;

  const _TransactionRow({required this.item});

  static String _semanticsLabel(TransactionRecord item) {
    final dateStr = DateFormat('d MMMM').format(item.occurredAt);
    final String amountStr;
    if (item.signedAmount.isNegative) {
      amountStr = 'minus ${item.amount.formatted}';
    } else if (item.signedAmount.isZero) {
      amountStr = item.amount.formatted;
    } else {
      amountStr = 'plus ${item.amount.formatted}';
    }
    final relationship = item.isReversal
        ? 'reversal'
        : item.reversedByTransactionId != null
        ? 'reversed'
        : null;
    return [
      item.title,
      dateStr,
      amountStr,
      item.status.label.toLowerCase(),
      ...?relationship == null ? null : [relationship],
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    final icon = activityKindIcon(item.kind);
    final dateStr = DateFormat('d MMM').format(item.occurredAt);
    final subtitleText = [
      if (item.isReversal) 'Reversal',
      dateStr,
      if (item.reversedByTransactionId != null) 'Reversed',
      if (item.paymentMethod != null) item.paymentMethod!.label,
    ].join(' · ');

    final trailingColumn = Column(
      crossAxisAlignment: isLargeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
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
    );

    return Semantics(
      label: _semanticsLabel(item),
      container: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => context.go(RouteNames.activityDetailPath(item.id)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s12,
            ),
            child: isLargeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                              children: [
                                Text(
                                  item.title,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s4),
                                Text(
                                  subtitleText,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      trailingColumn,
                    ],
                  )
                : Row(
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
                              subtitleText,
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
                        child: trailingColumn,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _ActivitySkeleton extends StatelessWidget {
  const _ActivitySkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placeholderColor = theme.colorScheme.surfaceContainer;

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        // Filter bar skeleton
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            children: [
              for (int i = 0; i < AppSpacing.skeletonChipCount; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.s8),
                Container(
                  width: AppSpacing.skeletonChipWidth,
                  height: AppSpacing.chipMinHeight,
                  decoration: BoxDecoration(
                    color: placeholderColor,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        Container(
          width: AppSpacing.skeletonTextWidthMedium,
          height: AppSpacing.s16,
          decoration: BoxDecoration(
            color: placeholderColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              children: [
                for (int i = 0; i < AppSpacing.skeletonRowCount; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.s16),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: AppSpacing.iconAvatarRadius,
                        backgroundColor: placeholderColor,
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: AppSpacing.skeletonTextWidthMedium,
                              height: AppSpacing.s16,
                              decoration: BoxDecoration(
                                color: placeholderColor,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusControl,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s4),
                            Container(
                              width: AppSpacing.skeletonTextWidthShort,
                              height: AppSpacing.s12,
                              decoration: BoxDecoration(
                                color: placeholderColor,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusControl,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: AppSpacing.skeletonTextWidthShort,
                        height: AppSpacing.s20,
                        decoration: BoxDecoration(
                          color: placeholderColor,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusControl,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
