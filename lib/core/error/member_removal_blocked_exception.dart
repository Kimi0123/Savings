enum MemberRemovalBlockReason { pendingPayments, isOwner, lastTreasurer }

class MemberRemovalBlockedException implements Exception {
  final MemberRemovalBlockReason reason;
  const MemberRemovalBlockedException(this.reason);
  @override
  String toString() => reason.name;
}
