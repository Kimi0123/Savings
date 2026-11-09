import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/utils/calendar_date_utils.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../../members/presentation/widgets/member_avatar.dart';
import '../../domain/entities/contribution_obligation.dart';
import '../../domain/entities/contribution_period.dart';
import '../providers/contributions_providers.dart';

const _loadError =
    "We couldn't load contributions. Check your connection and try again.";

/// Displays the obligation and ledger summary for one contribution period.
class ContributionPeriodScreen extends ConsumerWidget {
  /// Period identifier formatted as `YYYY-MM`.
  final String periodId;

  /// Creates a [ContributionPeriodScreen].
  const ContributionPeriodScreen({super.key, required this.periodId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(contributionPeriodProvider(periodId));
    final title = period.value == null
        ? 'Contributions'
        : DateFormat('MMMM y').format(period.value!.summary.month);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: period.when(
        loading: () => const _PeriodSkeleton(),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppErrorState(
              message: _loadError,
              onRetry: () =>
                  ref.invalidate(contributionPeriodProvider(periodId)),
            ),
          ],
        ),
        data: (detail) => detail == null
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  AppEmptyState(
                    icon: Icons.search_off,
                    title: 'Period not found',
                    message: 'This contribution period is unavailable.',
                  ),
                ],
              )
            : _PeriodContent(detail: detail),
      ),
    );
  }
}

class _PeriodContent extends ConsumerWidget {
  final ContributionPeriodDetail detail;

  const _PeriodContent({required this.detail});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = detail.summary;
    final now = ref.watch(clockProvider)();
    final relativeDue = summary.isCurrent
        ? ' · ${CalendarDateUtils.relativeDueLabel(CalendarDateUtils.daysBetween(now, summary.dueDate))}'
        : '';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppSpacing.screenPadding,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.authContentMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PeriodSummaryCard(
                  detail: detail,
                  dueLabel:
                      'Due ${DateFormat('d MMM y').format(summary.dueDate)}$relativeDue',
                ),
                _ViewerPaymentAction(
                  periodId: summary.id,
                  obligations: detail.obligations,
                ),
                const SizedBox(height: AppSpacing.s16),
                Text(
                  'Member obligations',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s8),
                Card(
                  child: Column(
                    children: [
                      for (
                        var index = 0;
                        index < detail.obligations.length;
                        index++
                      ) ...[
                        if (index > 0) const Divider(height: 1),
                        _ObligationRow(obligation: detail.obligations[index]),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                const Text(
                  "Amounts follow the group's current monthly contribution. Payments from members who have since left stay in the group's records.",
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ViewerPaymentAction extends StatelessWidget {
  final String periodId;
  final List<ContributionObligation> obligations;

  const _ViewerPaymentAction({
    required this.periodId,
    required this.obligations,
  });

  @override
  Widget build(BuildContext context) {
    ContributionObligation? viewerObligation;
    for (final obligation in obligations) {
      if (obligation.isCurrentUser) {
        viewerObligation = obligation;
        break;
      }
    }
    if (viewerObligation == null) return const SizedBox.shrink();

    final submitButton = SizedBox(
      height: AppSpacing.minTapTarget,
      child: FilledButton(
        onPressed: () => context.push(RouteNames.submitPaymentPath(periodId)),
        child: const Text('Submit payment'),
      ),
    );

    return switch (viewerObligation.status) {
      PaymentStatus.notSubmitted || PaymentStatus.overdue => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s16),
        child: submitButton,
      ),
      PaymentStatus.rejected => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Your last payment was rejected. You can submit again.'),
            const SizedBox(height: AppSpacing.s8),
            submitButton,
          ],
        ),
      ),
      PaymentStatus.pendingVerification => const Padding(
        padding: EdgeInsets.only(top: AppSpacing.s16),
        child: Text('Your payment is waiting for verification.'),
      ),
      PaymentStatus.verified => const SizedBox.shrink(),
    };
  }
}

class _PeriodSummaryCard extends StatelessWidget {
  final ContributionPeriodDetail detail;
  final String dueLabel;

  const _PeriodSummaryCard({required this.detail, required this.dueLabel});

  @override
  Widget build(BuildContext context) {
    final summary = detail.summary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SummaryRow(label: 'Expected total', amount: summary.expectedTotal),
            const SizedBox(height: AppSpacing.s8),
            _SummaryRow(
              label: 'Verified received',
              amount: summary.verifiedReceived,
            ),
            if (!summary.pendingTotal.isZero) ...[
              const SizedBox(height: AppSpacing.s8),
              _SummaryRow(label: 'Pending', amount: summary.pendingTotal),
              const SizedBox(height: AppSpacing.s4),
              Text(
                'Not included in verified total',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s12),
            Text(dueLabel),
            const SizedBox(height: AppSpacing.s12),
            AppStatusChip(status: summary.aggregateStatus),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final Money amount;

  const _SummaryRow({required this.label, required this.amount});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.s8,
    runSpacing: AppSpacing.s4,
    alignment: WrapAlignment.spaceBetween,
    children: [
      Text(label),
      Text(
        amount.formatted,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _ObligationRow extends StatelessWidget {
  final ContributionObligation obligation;

  const _ObligationRow({required this.obligation});

  @override
  Widget build(BuildContext context) {
    final name = obligation.isCurrentUser
        ? '${obligation.memberName} (you)'
        : obligation.memberName;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MemberAvatar(name: obligation.memberName),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.s4),
                      AppStatusChip(status: obligation.status),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.s48),
              child: Wrap(
                spacing: AppSpacing.s16,
                runSpacing: AppSpacing.s4,
                children: [
                  Text(
                    obligation.paid.isZero ? '—' : obligation.paid.formatted,
                  ),
                  if (obligation.recordedAt != null)
                    Text(DateFormat('d MMM').format(obligation.recordedAt!)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodSkeleton extends StatelessWidget {
  const _PeriodSkeleton();

  @override
  Widget build(BuildContext context) {
    final placeholderColor = Theme.of(context).colorScheme.surfaceContainerHigh;
    return ListView(
      padding: AppSpacing.screenPadding,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (
                  var index = 0;
                  index < AppSpacing.skeletonRowCount;
                  index++
                )
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s8,
                    ),
                    child: Container(
                      width: index.isEven
                          ? AppSpacing.skeletonTextWidthMedium
                          : AppSpacing.skeletonTextWidthShort,
                      height: AppSpacing.s16,
                      color: placeholderColor,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Card(child: ListTile()),
        const Card(child: ListTile()),
      ],
    );
  }
}
