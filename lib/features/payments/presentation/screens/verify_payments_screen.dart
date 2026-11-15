import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/entities/pending_review.dart';
import '../../domain/entities/rejection_reason.dart';
import '../../domain/payment_review_exception.dart';
import '../providers/payments_providers.dart';

const _loadError =
    "We couldn't load payments to verify. Check your connection and try again.";
const _accessError = "You can't verify payments for this group.";

/// Shows pending payments to an active group treasurer for review.
class VerifyPaymentsScreen extends ConsumerWidget {
  /// Creates a [VerifyPaymentsScreen].
  const VerifyPaymentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(pendingReviewsProvider);
    final isReviewing = ref.watch(reviewPaymentControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Verify payments')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pendingReviewsProvider);
          try {
            await ref.read(pendingReviewsProvider.future);
          } catch (_) {
            // The provider retains the error for its fixed error state.
          }
        },
        child: reviews.when(
          loading: () => const _ReviewsSkeleton(),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              AppErrorState(
                message:
                    error is PermissionDeniedException ||
                        error is GroupAccessException
                    ? _accessError
                    : _loadError,
                onRetry: () => ref.invalidate(pendingReviewsProvider),
              ),
            ],
          ),
          data: (items) => items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    AppEmptyState(
                      icon: Icons.task_alt_outlined,
                      title: 'Nothing to verify',
                      message: 'New payment submissions will appear here.',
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
                            for (final review in items) ...[
                              _ReviewCard(
                                review: review,
                                isReviewing: isReviewing,
                              ),
                              const SizedBox(height: AppSpacing.s12),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ReviewCard extends ConsumerWidget {
  final PendingPaymentReview review;
  final bool isReviewing;

  const _ReviewCard({required this.review, required this.isReviewing});

  Future<void> _verify(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify this payment?'),
        content: Text(
          "Confirm that you received ${review.amount.formatted} from ${review.memberName} by ${review.method?.label ?? 'Method not recorded'}. It will be added to the group's verified balance.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _runReview(context, ref, isVerify: true);
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final decision = await showDialog<_RejectDecision>(
      context: context,
      builder: (context) => _RejectPaymentDialog(memberName: review.memberName),
    );
    if (decision == null || !context.mounted) return;
    await _runReview(
      context,
      ref,
      isVerify: false,
      reason: decision.reason,
      note: decision.note,
    );
  }

  Future<void> _runReview(
    BuildContext context,
    WidgetRef ref, {
    required bool isVerify,
    RejectionReason? reason,
    String? note,
  }) async {
    try {
      final controller = ref.read(reviewPaymentControllerProvider.notifier);
      if (isVerify) {
        await controller.verify(review.submissionId);
      } else {
        await controller.reject(review.submissionId, reason!, note);
      }
      if (!context.mounted) return;
      _showMessage(context, isVerify ? 'Payment verified' : 'Payment rejected');
    } on PaymentReviewException catch (error) {
      if (!context.mounted) return;
      _showMessage(context, _reviewError(error.code));
    } on ApiException catch (e) {
      if (!context.mounted) return;
      _showMessage(
        context,
        e.code == 'idempotency_conflict'
            ? e.message
            : "We couldn't update this payment. Please try again.",
      );
    } on PermissionDeniedException {
      if (!context.mounted) return;
      _showMessage(context, _accessError);
    } on GroupAccessException {
      if (!context.mounted) return;
      _showMessage(context, _accessError);
    } catch (_) {
      if (!context.mounted) return;
      _showMessage(
        context,
        "We couldn't update this payment. Please try again.",
      );
    }
  }

  String _reviewError(PaymentReviewErrorCode code) => switch (code) {
    PaymentReviewErrorCode.alreadyReviewed =>
      'This payment has already been reviewed.',
    PaymentReviewErrorCode.ownSubmission =>
      'Another treasurer must review your own payment.',
    PaymentReviewErrorCode.notFound => 'This payment could not be found.',
    PaymentReviewErrorCode.invalidInput => 'Check the details and try again.',
  };

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Semantics(liveRegion: true, child: Text(message))),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = DateFormat('MMMM y').format(review.periodMonth);
    final submitted = DateFormat('d MMM y').format(review.submittedAt);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              review.memberName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(month),
            const SizedBox(height: AppSpacing.s4),
            Text(review.amount.formatted),
            const SizedBox(height: AppSpacing.s4),
            Text(review.method?.label ?? 'Method not recorded'),
            if (review.reference case final reference?) ...[
              const SizedBox(height: AppSpacing.s8),
              const Text('Reference'),
              SelectableText(reference),
            ],
            if (review.note case final note?) ...[
              const SizedBox(height: AppSpacing.s8),
              Text('Note: $note'),
            ],
            const SizedBox(height: AppSpacing.s8),
            Text('Submitted $submitted'),
            const SizedBox(height: AppSpacing.s12),
            SizedBox(
              width: double.infinity,
              height: AppSpacing.minTapTarget,
              child: FilledButton(
                onPressed: isReviewing ? null : () => _verify(context, ref),
                child: const Text('Verify'),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            SizedBox(
              width: double.infinity,
              height: AppSpacing.minTapTarget,
              child: OutlinedButton(
                onPressed: isReviewing ? null : () => _reject(context, ref),
                child: const Text('Reject'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RejectDecision {
  final RejectionReason reason;
  final String? note;

  const _RejectDecision({required this.reason, required this.note});
}

class _RejectPaymentDialog extends StatefulWidget {
  final String memberName;

  const _RejectPaymentDialog({required this.memberName});

  @override
  State<_RejectPaymentDialog> createState() => _RejectPaymentDialogState();
}

class _RejectPaymentDialogState extends State<_RejectPaymentDialog> {
  RejectionReason? _reason;
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Reject this payment?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Choose a reason for rejecting ${widget.memberName}’s payment.'),
        RadioGroup<RejectionReason>(
          groupValue: _reason,
          onChanged: (value) => setState(() => _reason = value),
          child: Column(
            children: [
              for (final reason in RejectionReason.values)
                RadioListTile<RejectionReason>(
                  value: reason,
                  title: Text(reason.label),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        TextField(
          controller: _noteController,
          maxLength: 200,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Note (optional)',
            alignLabelWithHint: true,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _reason == null
            ? null
            : () => Navigator.pop(
                context,
                _RejectDecision(reason: _reason!, note: _noteController.text),
              ),
        child: const Text('Reject'),
      ),
    ],
  );
}

class _ReviewsSkeleton extends StatelessWidget {
  const _ReviewsSkeleton();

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
                height: AppSpacing.s48,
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
