import '../../../../shared/enums/payment_method.dart';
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
  });

  /// Returns the authenticated member's contribution submissions.
  Future<List<PaymentSubmission>> getMyPayments({required String groupId});
}
