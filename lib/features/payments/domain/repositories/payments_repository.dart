import '../../../../shared/enums/payment_method.dart';
import '../entities/pending_review.dart';
import '../entities/rejection_reason.dart';
import '../entities/payment_submission.dart';

/// Records and queries a member's out-of-app payment submissions.
abstract interface class PaymentsRepository {
  /// Records a payment against an open contribution period.
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  });

  /// Returns the authenticated member's contribution submissions.
  Future<List<PaymentSubmission>> getMyPayments({required String groupId});

  /// Returns pending contribution submissions for the active treasurer.
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  });

  /// Verifies a pending contribution submission.
  Future<void> verifyPayment({
    required String groupId,
    required String submissionId,
    String? idempotencyKey,
  });

  /// Rejects a pending contribution submission with a reason and optional note.
  Future<void> rejectPayment({
    required String groupId,
    required String submissionId,
    required RejectionReason reason,
    String? note,
    String? idempotencyKey,
  });
}
