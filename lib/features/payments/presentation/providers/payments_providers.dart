import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../contributions/presentation/providers/contributions_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../members/presentation/providers/members_providers.dart';
import '../../../notifications/presentation/providers/updates_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../transactions/presentation/providers/transactions_providers.dart';
import '../../data/repositories/api_payments_repository.dart';
import '../../data/repositories/mock_payments_repository.dart';
import '../../domain/entities/pending_review.dart';
import '../../domain/entities/rejection_reason.dart';
import '../../domain/entities/payment_submission.dart';
import '../../domain/repositories/payments_repository.dart';

/// Direct provider for the API-backed [PaymentsRepository].
final apiPaymentsRepositoryProvider = Provider<PaymentsRepository>((ref) {
  return ApiPaymentsRepository(client: ref.watch(apiClientProvider));
});

/// Provider exposing the active [PaymentsRepository].
final paymentsRepositoryProvider = Provider<PaymentsRepository>((ref) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiPaymentsRepositoryProvider);
  }
  final store = ref.watch(mockGroupStoreProvider);
  return MockPaymentsRepository(
    store: store,
    groups: store.groups,
    currentUser: () => switch (ref.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Loads the authenticated member's payment submissions.
final myPaymentsProvider = FutureProvider.autoDispose<List<PaymentSubmission>>((
  ref,
) async {
  final groupId = requireGroupId(ref);
  return ref.watch(paymentsRepositoryProvider).getMyPayments(groupId: groupId);
}, retry: noAutoRetry);

/// Loads pending payment submissions for the active treasurer.
final pendingReviewsProvider =
    FutureProvider.autoDispose<List<PendingPaymentReview>>((ref) async {
      final groupId = requireGroupId(ref);
      return ref
          .watch(paymentsRepositoryProvider)
          .getPendingReviews(groupId: groupId);
    }, retry: noAutoRetry);

/// Records payment submissions while preventing duplicate in-flight requests.
class SubmitPaymentController extends Notifier<bool> {
  final _slot = IdempotencySlot();

  @override
  bool build() => false;

  /// Submits the viewer's payment for a contribution period.
  Future<void> submit({
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  }) async {
    if (state) return;
    state = true;
    final fingerprint =
        '$periodId|${method.name}|${reference?.trim() ?? ''}|${note?.trim() ?? ''}';
    final key = idempotencyKey ?? _slot.getOrCreateKey(fingerprint);
    try {
      await ref
          .read(paymentsRepositoryProvider)
          .submitPayment(
            groupId: requireGroupId(ref),
            periodId: periodId,
            method: method,
            reference: reference,
            note: note,
            idempotencyKey: key,
          );
      _slot.reset();
      ref.invalidate(contributionPeriodsProvider);
      ref.invalidate(contributionPeriodProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(transactionsProvider);
      ref.invalidate(membersProvider);
      ref.invalidate(updatesProvider);
      ref.invalidate(myPaymentsProvider);
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        _slot.onNetworkError();
      } else {
        _slot.reset();
      }
      rethrow;
    } catch (_) {
      _slot.reset();
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

/// Tracks an in-flight payment submission.
final submitPaymentControllerProvider =
    NotifierProvider<SubmitPaymentController, bool>(
      SubmitPaymentController.new,
    );

/// Verifies or rejects payments while preventing duplicate in-flight reviews.
class ReviewPaymentController extends Notifier<bool> {
  final _verifySlots = IdempotencySlotMap();
  final _rejectSlots = IdempotencySlotMap();

  @override
  bool build() => false;

  Future<void> _review(
    Future<void> Function(PaymentsRepository repository, String groupId)
    operation, {
    VoidCallback? onSuccess,
    VoidCallback? onNonNetworkError,
    VoidCallback? onNetworkError,
  }) async {
    if (state) return;
    state = true;
    try {
      final groupId = requireGroupId(ref);
      await operation(ref.read(paymentsRepositoryProvider), groupId);
      onSuccess?.call();
      if (!ref.mounted) return;
      ref.invalidate(pendingReviewsProvider);
      ref.invalidate(myPaymentsProvider);
      ref.invalidate(contributionPeriodsProvider);
      ref.invalidate(contributionPeriodProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(transactionsProvider);
      ref.invalidate(membersProvider);
      ref.invalidate(updatesProvider);
      ref.invalidate(profileProvider);
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        onNetworkError?.call();
      } else {
        onNonNetworkError?.call();
      }
      rethrow;
    } catch (_) {
      onNonNetworkError?.call();
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  /// Verifies a pending contribution submission.
  Future<void> verify(String submissionId, {String? idempotencyKey}) {
    final key =
        idempotencyKey ??
        _verifySlots.getOrCreateKey(submissionId, submissionId);
    return _review(
      (repository, groupId) => repository.verifyPayment(
        groupId: groupId,
        submissionId: submissionId,
        idempotencyKey: key,
      ),
      onSuccess: () => _verifySlots.reset(submissionId),
      onNonNetworkError: () => _verifySlots.reset(submissionId),
      onNetworkError: () => _verifySlots.onNetworkError(submissionId),
    );
  }

  /// Rejects a pending contribution submission.
  Future<void> reject(
    String submissionId,
    RejectionReason reason,
    String? note, {
    String? idempotencyKey,
  }) {
    final fingerprint = '${reason.name}|${note?.trim() ?? ''}';
    final key =
        idempotencyKey ??
        _rejectSlots.getOrCreateKey(submissionId, fingerprint);
    return _review(
      (repository, groupId) => repository.rejectPayment(
        groupId: groupId,
        submissionId: submissionId,
        reason: reason,
        note: note,
        idempotencyKey: key,
      ),
      onSuccess: () => _rejectSlots.reset(submissionId),
      onNonNetworkError: () => _rejectSlots.reset(submissionId),
      onNetworkError: () => _rejectSlots.onNetworkError(submissionId),
    );
  }
}

/// Provider exposing the in-flight payment-review state.
final reviewPaymentControllerProvider =
    NotifierProvider<ReviewPaymentController, bool>(
      ReviewPaymentController.new,
    );
