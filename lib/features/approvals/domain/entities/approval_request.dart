import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/models/money.dart';

enum ApprovalStatus { open, approved, rejected, cancelled, expired, executed }

extension ApprovalStatusLabel on ApprovalStatus {
  String get label => switch (this) {
    ApprovalStatus.open => 'Open',
    ApprovalStatus.approved => 'Approved',
    ApprovalStatus.rejected => 'Rejected',
    ApprovalStatus.cancelled => 'Cancelled',
    ApprovalStatus.expired => 'Expired',
    ApprovalStatus.executed => 'Executed',
  };
}

enum ApprovalVoteChoice { approve, reject }

class ApprovalVoteRecord {
  final String memberId;
  final String memberName;
  final ApprovalVoteChoice choice;
  final DateTime at;

  const ApprovalVoteRecord({
    required this.memberId,
    required this.memberName,
    required this.choice,
    required this.at,
  });

  @override
  bool operator ==(Object other) =>
      other is ApprovalVoteRecord &&
      other.memberId == memberId &&
      other.memberName == memberName &&
      other.choice == choice &&
      other.at == at;

  @override
  int get hashCode => Object.hash(memberId, memberName, choice, at);
}

class ApprovalRequest {
  final String id;
  final ActivityKind kind;
  final String title;
  final String payee;
  final String? description;
  final Money amount;
  final String requesterMemberId;
  final String requesterName;
  final DateTime createdAt;
  final DateTime expiresAt;
  final ApprovalStatus status;
  final int eligibleCount;
  final int approveCount;
  final int rejectCount;
  final int votesNeeded;
  final List<ApprovalVoteRecord> votes;
  final ApprovalVoteChoice? myVote;
  final bool isMine;
  final bool canVote;
  final DateTime? closedAt;
  final String? executedTransactionId;

  const ApprovalRequest({
    required this.id,
    required this.kind,
    required this.title,
    required this.payee,
    required this.description,
    required this.amount,
    required this.requesterMemberId,
    required this.requesterName,
    required this.createdAt,
    required this.expiresAt,
    required this.status,
    required this.eligibleCount,
    required this.approveCount,
    required this.rejectCount,
    required this.votesNeeded,
    required this.votes,
    required this.myVote,
    required this.isMine,
    required this.canVote,
    required this.closedAt,
    required this.executedTransactionId,
  });

  @override
  bool operator ==(Object other) =>
      other is ApprovalRequest &&
      other.id == id &&
      other.kind == kind &&
      other.title == title &&
      other.payee == payee &&
      other.description == description &&
      other.amount == amount &&
      other.requesterMemberId == requesterMemberId &&
      other.requesterName == requesterName &&
      other.createdAt == createdAt &&
      other.expiresAt == expiresAt &&
      other.status == status &&
      other.eligibleCount == eligibleCount &&
      other.approveCount == approveCount &&
      other.rejectCount == rejectCount &&
      other.votesNeeded == votesNeeded &&
      _listEquals(other.votes, votes) &&
      other.myVote == myVote &&
      other.isMine == isMine &&
      other.canVote == canVote &&
      other.closedAt == closedAt &&
      other.executedTransactionId == executedTransactionId;

  @override
  int get hashCode => Object.hashAll([
    id,
    kind,
    title,
    payee,
    description,
    amount,
    requesterMemberId,
    requesterName,
    createdAt,
    expiresAt,
    status,
    eligibleCount,
    approveCount,
    rejectCount,
    votesNeeded,
    Object.hashAll(votes),
    myVote,
    isMine,
    canVote,
    closedAt,
    executedTransactionId,
  ]);
}

bool _listEquals(List<ApprovalVoteRecord> a, List<ApprovalVoteRecord> b) =>
    a.length == b.length && a.indexed.every((item) => item.$2 == b[item.$1]);
