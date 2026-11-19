import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/models/money.dart';
import '../entities/approval_request.dart';

abstract interface class ApprovalsRepository {
  Future<List<ApprovalRequest>> getApprovals({required String groupId});
  Future<ApprovalRequest?> getApproval({
    required String groupId,
    required String requestId,
  });
  Future<ApprovalRequest> createApproval({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required String title,
    required String payee,
    String? description,
    String? idempotencyKey,
  });
  Future<ApprovalRequest> vote({
    required String groupId,
    required String requestId,
    required ApprovalVoteChoice choice,
    String? idempotencyKey,
  });
  Future<ApprovalRequest> cancelApproval({
    required String groupId,
    required String requestId,
    String? idempotencyKey,
  });
  Future<ApprovalRequest> executeApproval({
    required String groupId,
    required String requestId,
    PaymentMethod? method,
    String? idempotencyKey,
  });
}
