import 'entities/approval_request.dart';

int votesNeeded(int eligible) => eligible ~/ 2 + 1;

ApprovalStatus resolveOpenStatus({
  required int eligible,
  required int approvals,
  required int rejections,
}) {
  if (approvals >= votesNeeded(eligible)) return ApprovalStatus.approved;
  if (eligible - rejections < votesNeeded(eligible)) {
    return ApprovalStatus.rejected;
  }
  return ApprovalStatus.open;
}
