enum ApprovalErrorCode {
  invalidInput,
  insufficientBalance,
  notEnoughMembers,
  notFound,
  notOpen,
  notApproved,
  alreadyVoted,
  notEligible,
  ownRequest,
  alreadyExecuted,
}

class ApprovalException implements Exception {
  final ApprovalErrorCode code;
  const ApprovalException(this.code);
  @override
  String toString() => code.name;
}
