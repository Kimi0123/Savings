import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/transaction_recording_exception.dart';
import '../../domain/transaction_validators.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../providers/transactions_providers.dart';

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
    final profileAsync = ref.watch(profileProvider);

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
            final relatedAsync = record.reversesTransactionId != null
                ? ref.watch(
                    transactionDetailProvider(record.reversesTransactionId!),
                  )
                : record.reversedByTransactionId != null
                ? ref.watch(
                    transactionDetailProvider(record.reversedByTransactionId!),
                  )
                : null;
            final related = switch (relatedAsync) {
              AsyncData(:final value) => value,
              _ => null,
            };
            final canReverse = switch (profileAsync) {
              AsyncData(:final value) => value.roles.contains(
                GroupRole.treasurer,
              ),
              _ => false,
            };

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPadding,
              children: [
                _HeroCard(record: record),
                const SizedBox(height: AppSpacing.s16),
                _DetailsCard(record: record, related: related),
                const SizedBox(height: AppSpacing.s16),
                _BalanceEffectCard(record: record, related: related),
                if (record.reversedByTransactionId != null) ...[
                  const SizedBox(height: AppSpacing.s16),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(label: Text('Reversed')),
                  ),
                  Text(
                    'Reversed by: ${related?.title ?? 'Reversal'} on ${related == null ? '' : DateFormat('d MMM y').format(related.occurredAt)}',
                  ),
                ],
                if (canReverse &&
                    record.status == PaymentStatus.verified &&
                    (record.kind == ActivityKind.interest ||
                        record.kind == ActivityKind.expense) &&
                    !record.isReversal &&
                    record.reversedByTransactionId == null) ...[
                  const SizedBox(height: AppSpacing.s16),
                  OutlinedButton(
                    onPressed: () => _showReverseDialog(context, ref, record),
                    child: const Text('Reverse this transaction'),
                  ),
                ],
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

  Future<void> _showReverseDialog(
    BuildContext context,
    WidgetRef ref,
    TransactionRecord record,
  ) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) {
          final validation = validateReversalReason(controller.text);
          return AlertDialog(
            title: const Text('Reverse this transaction?'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'A new entry will be added that cancels this one. The original stays in the records.',
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: 'Reason',
                      errorText: controller.text.isEmpty ? null : validation,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: validation == null
                    ? () => Navigator.of(
                        dialogContext,
                      ).pop(controller.text.trim())
                    : null,
                child: const Text('Reverse'),
              ),
            ],
          );
        },
      ),
    );
    await Future<void>.delayed(kThemeAnimationDuration);
    controller.dispose();
    if (reason == null || !context.mounted) return;
    try {
      await ref
          .read(reverseTransactionControllerProvider.notifier)
          .reverse(transactionId: record.id, reason: reason);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Transaction reversed')));
    } on TransactionRecordingException catch (error) {
      final message = switch (error.code) {
        TransactionRecordingErrorCode.alreadyReversed =>
          'This transaction has already been reversed.',
        TransactionRecordingErrorCode.notReversible =>
          "This transaction can't be reversed.",
        TransactionRecordingErrorCode.insufficientBalance =>
          "The group's verified balance is too low to reverse this transaction.",
        TransactionRecordingErrorCode.invalidInput =>
          'Check the reason and try again.',
        _ => "We couldn't reverse this transaction. Please try again.",
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'idempotency_conflict'
                ? e.message
                : "We couldn't reverse this transaction. Please try again.",
          ),
        ),
      );
    } on PermissionDeniedException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You can't reverse transactions for this group."),
        ),
      );
    } on GroupAccessException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You can't reverse transactions for this group."),
        ),
      );
    } on Exception {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "We couldn't reverse this transaction. Please try again.",
          ),
        ),
      );
    }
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
  final TransactionRecord? related;

  const _DetailsCard({required this.record, this.related});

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
      if (record.isReversal)
        _DetailRow(
          label: 'Reverses',
          valueWidget: Text(related?.title ?? 'Earlier transaction'),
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
              if (i > 0) const Divider(height: AppSpacing.dividerHeight),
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
  final TransactionRecord? related;

  const _BalanceEffectCard({required this.record, this.related});

  String _balanceEffectSentence() {
    if (record.isReversal) {
      return 'Reverses an earlier entry. Included in the verified balance.';
    }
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
                for (int i = 0; i < AppSpacing.skeletonRowCount; i++) ...[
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
