import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/payment_submission.dart';
import '../providers/payments_providers.dart';

const _loadError =
    "We couldn't load your payments. Check your connection and try again.";

/// Shows the authenticated member's recorded payment submissions.
class MyPaymentsScreen extends ConsumerWidget {
  /// Creates a [MyPaymentsScreen].
  const MyPaymentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(myPaymentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My payments')),
      body: payments.when(
        loading: () => const _PaymentsSkeleton(),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppErrorState(
              message: _loadError,
              onRetry: () => ref.invalidate(myPaymentsProvider),
            ),
          ],
        ),
        data: (items) => items.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  AppEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No payments yet',
                    message: 'Your submitted payments will appear here.',
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.authContentMaxWidth,
                      ),
                      child: Column(
                        children: [
                          for (final item in items) ...[
                            _PaymentRow(payment: item),
                            const SizedBox(height: AppSpacing.s12),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  final PaymentSubmission payment;

  const _PaymentRow({required this.payment});

  @override
  Widget build(BuildContext context) {
    final month = DateFormat('MMMM y').format(payment.periodMonth);
    final referenceLabel = switch (payment.reference) {
      null => null,
      final reference =>
        'Ref ••••${reference.substring(reference.length > 4 ? reference.length - 4 : 0)}',
    };
    final referenceLabels = switch (referenceLabel) {
      null => null,
      final label => [label],
    };
    final submittedDate = DateFormat('d MMM y').format(payment.submittedAt);
    final semanticsLabel = [
      month,
      payment.amount.formatted,
      payment.method?.label ?? 'Method not recorded',
      ...?referenceLabels,
      submittedDate,
      payment.status.label,
      if (payment.status == PaymentStatus.rejected &&
          payment.rejectionReason != null)
        'Rejected: ${payment.rejectionReason!.label}',
      if (payment.status == PaymentStatus.rejected &&
          payment.rejectionNote != null)
        payment.rejectionNote!,
    ].join(', ');

    return Semantics(
      container: true,
      label: semanticsLabel,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(month, style: Theme.of(context).textTheme.titleMedium),
                  AppStatusChip(status: payment.status),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(payment.amount.formatted),
              const SizedBox(height: AppSpacing.s4),
              Text(payment.method?.label ?? 'Method not recorded'),
              ...switch (referenceLabel) {
                null => const [],
                final label => [
                  const SizedBox(height: AppSpacing.s4),
                  Text(label),
                ],
              },
              const SizedBox(height: AppSpacing.s4),
              Text(submittedDate),
              if (payment.status == PaymentStatus.rejected &&
                  payment.rejectionReason != null) ...[
                const SizedBox(height: AppSpacing.s8),
                Text('Rejected: ${payment.rejectionReason!.label}'),
              ],
              if (payment.status == PaymentStatus.rejected &&
                  payment.rejectionNote != null) ...[
                const SizedBox(height: AppSpacing.s4),
                Text(payment.rejectionNote!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentsSkeleton extends StatelessWidget {
  const _PaymentsSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;
    return ListView(
      padding: AppSpacing.screenPadding,
      children: [
        for (var index = 0; index < AppSpacing.skeletonRowCount; index++) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Container(
                height: AppSpacing.s24,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}
