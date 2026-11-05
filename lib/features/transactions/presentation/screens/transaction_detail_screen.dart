import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/transaction_record.dart';
import '../providers/transactions_providers.dart';

const double _kDividerHeight = 1.0;
const int _kSkeletonRowCount = 4;

/// Screen presenting the full audit detail for an individual transaction record.
class TransactionDetailScreen extends ConsumerWidget {
  /// Unique identifier of the transaction to display.
  final String transactionId;

  /// Creates a const [TransactionDetailScreen].
  const TransactionDetailScreen({super.key, required this.transactionId});

  Future<void> _handleRefresh(WidgetRef ref) async {
    ref.invalidate(transactionDetailProvider(transactionId));
    try {
      await ref.read(transactionDetailProvider(transactionId).future);
    } catch (_) {
      // Errors are handled and presented through AsyncValue.when.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(transactionDetailProvider(transactionId));

    return Scaffold(
      appBar: AppBar(title: const Text('Transaction')),
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(ref),
        child: detailAsync.when(
          loading: () => const _TransactionDetailSkeleton(),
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
                          "We couldn't load transaction details. Check your connection and try again.",
                      onRetry: () => ref.invalidate(
                        transactionDetailProvider(transactionId),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          data: (record) {
            if (record == null) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: AppSpacing.s64),
                  AppEmptyState(
                    icon: LucideIcons.fileX,
                    title: 'Transaction not found',
                    message: 'This transaction could not be found.',
                  ),
                ],
              );
            }

            final theme = Theme.of(context);

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPadding,
              children: [
                _HeroCard(record: record),
                const SizedBox(height: AppSpacing.s16),
                _DetailsCard(record: record),
                const SizedBox(height: AppSpacing.s16),
                _BalanceEffectCard(record: record),
                const SizedBox(height: AppSpacing.s16),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                  ),
                  child: Text(
                    'Recorded entries are not edited or deleted. Corrections are made by a reversing or adjusting entry.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final TransactionRecord record;

  const _HeroCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          children: [
            Text(
              record.signedAmount.formattedSigned,
              style: AppTypography.amount(color: theme.colorScheme.onSurface),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s8),
            AppStatusChip(status: record.status),
            const SizedBox(height: AppSpacing.s12),
            Text(
              record.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  final TransactionRecord record;

  const _DetailsCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final rows = <Widget>[
      _DetailRow(
        label: 'Type',
        valueWidget: Text(
          record.kind.label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      _DetailRow(
        label: 'Date',
        valueWidget: Text(
          DateFormat('d MMMM y').format(record.occurredAt),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      if (record.memberName != null)
        _DetailRow(
          label: 'Member',
          valueWidget: Text(
            record.memberName!,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      if (record.paymentMethod != null)
        _DetailRow(
          label: 'Payment method',
          valueWidget: Text(
            record.paymentMethod!.label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      if (record.note != null)
        _DetailRow(
          label: 'Note',
          valueWidget: Text(
            record.note!,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      _DetailRow(
        label: 'Transaction ID',
        valueWidget: SelectableText(
          record.id,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          children: [
            for (int i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: _kDividerHeight),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final Widget valueWidget;

  const _DetailRow({required this.label, required this.valueWidget});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= AppSpacing.textScaleAdaptiveThreshold;

    if (isLargeText) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            valueWidget,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.s16),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: valueWidget),
          ),
        ],
      ),
    );
  }
}

class _BalanceEffectCard extends StatelessWidget {
  final TransactionRecord record;

  const _BalanceEffectCard({required this.record});

  String _balanceEffectSentence() {
    if (record.status == PaymentStatus.verified) {
      if (record.kind.isOutflow) {
        return 'Deducted from the verified balance.';
      } else {
        return 'Included in the verified balance.';
      }
    } else if (record.status == PaymentStatus.pendingVerification) {
      return 'Awaiting verification. Not included in the verified balance.';
    } else if (record.status == PaymentStatus.rejected) {
      return 'Rejected. Not included in the verified balance.';
    } else {
      return 'Not included in the verified balance.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Effect on balance',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(
              _balanceEffectSentence(),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionDetailSkeleton extends StatelessWidget {
  const _TransactionDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placeholderColor = theme.colorScheme.surfaceContainer;

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              children: [
                Container(
                  width: AppSpacing.skeletonTextWidthMedium,
                  height: AppSpacing.s32,
                  decoration: BoxDecoration(
                    color: placeholderColor,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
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
                const SizedBox(height: AppSpacing.s12),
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
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              children: [
                for (int i = 0; i < _kSkeletonRowCount; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.s16),
                  Container(
                    width: double.infinity,
                    height: AppSpacing.s20,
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
        ),
      ],
    );
  }
}
