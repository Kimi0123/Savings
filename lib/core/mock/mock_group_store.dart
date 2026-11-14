import '../../shared/enums/payment_method.dart';
import '../../shared/enums/activity_kind.dart';
import 'mock_ledger_data.dart';

enum MockInvitationStatus { pending, accepted, revoked }

/// Mock-only payment rejection reasons, kept in core to avoid feature imports.
enum MockRejectionReason { notReceived, wrongAmount, referenceNotFound, other }

enum MockApprovalStatus { open, approved, rejected, cancelled, executed }

class MockReconciliation {
  final String id;
  final String groupId;
  final DateTime statementDate;
  final int bankBalancePaisa;
  final int recordedBalancePaisa;
  final int differencePaisa;
  final String? note;
  final String recordedByUserId;
  final DateTime recordedAt;

  const MockReconciliation({
    required this.id,
    required this.groupId,
    required this.statementDate,
    required this.bankBalancePaisa,
    required this.recordedBalancePaisa,
    required this.differencePaisa,
    required this.note,
    required this.recordedByUserId,
    required this.recordedAt,
  });
}

class MockApprovalRequest {
  final String id;
  final String groupId;
  final ActivityKind kind;
  final String requesterMemberId;
  final String title;
  final String payee;
  final String? description;
  final int amountPaisa;
  final DateTime createdAt;
  final Set<String> eligibleMemberIds;
  final MockApprovalStatus status;
  final DateTime? closedAt;
  final String? executedEntryId;

  const MockApprovalRequest({
    required this.id,
    required this.groupId,
    required this.kind,
    required this.requesterMemberId,
    required this.title,
    required this.payee,
    required this.description,
    required this.amountPaisa,
    required this.createdAt,
    required this.eligibleMemberIds,
    required this.status,
    required this.closedAt,
    required this.executedEntryId,
  });

  MockApprovalRequest copyWith({
    MockApprovalStatus? status,
    DateTime? closedAt,
    String? executedEntryId,
  }) => MockApprovalRequest(
    id: id,
    groupId: groupId,
    kind: kind,
    requesterMemberId: requesterMemberId,
    title: title,
    payee: payee,
    description: description,
    amountPaisa: amountPaisa,
    createdAt: createdAt,
    eligibleMemberIds: eligibleMemberIds,
    status: status ?? this.status,
    closedAt: closedAt ?? this.closedAt,
    executedEntryId: executedEntryId ?? this.executedEntryId,
  );
}

class MockApprovalVote {
  final String requestId;
  final String memberId;
  final bool approve;
  final DateTime at;

  const MockApprovalVote({
    required this.requestId,
    required this.memberId,
    required this.approve,
    required this.at,
  });
}

class MockInvitation {
  final String id;
  final String groupId;
  final String code;
  MockInvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;

  MockInvitation({
    required this.id,
    required this.groupId,
    required this.code,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });
}

/// Mock of the server AuditLog for group configuration changes.
class MockAuditEntry {
  final String id, groupId, actorUserId, action, field, before, after;
  final DateTime at;
  const MockAuditEntry({
    required this.id,
    required this.groupId,
    required this.actorUserId,
    required this.action,
    required this.field,
    required this.before,
    required this.after,
    required this.at,
  });
}

/// Mock record linking a payment submission to its ledger entry.
class MockPaymentSubmission {
  /// Unique submission identifier.
  final String id;

  /// Group that owns the submission.
  final String groupId;

  /// Ledger entry created by the submission.
  final String ledgerEntryId;

  /// Roster member who submitted the payment.
  final String memberId;

  /// Payment channel used for the submission, if recorded.
  final PaymentMethod? method;

  /// Optional payment reference as entered by the member.
  final String? reference;

  /// Optional member-provided note.
  final String? note;

  /// Time the payment was submitted.
  final DateTime submittedAt;

  /// User who reviewed the payment, when reviewed.
  final String? reviewedByUserId;

  /// Time the payment was reviewed, when reviewed.
  final DateTime? reviewedAt;

  /// Rejection reason, when rejected.
  final MockRejectionReason? rejectionReason;

  /// Optional note supplied when rejecting the payment.
  final String? rejectionNote;

  /// Creates a [MockPaymentSubmission].
  const MockPaymentSubmission({
    required this.id,
    required this.groupId,
    required this.ledgerEntryId,
    required this.memberId,
    required this.method,
    required this.reference,
    required this.note,
    required this.submittedAt,
    this.reviewedByUserId,
    this.reviewedAt,
    this.rejectionReason,
    this.rejectionNote,
  });

  /// Returns a reviewed copy while preserving submission details.
  MockPaymentSubmission copyWith({
    String? reviewedByUserId,
    DateTime? reviewedAt,
    MockRejectionReason? rejectionReason,
    String? rejectionNote,
  }) => MockPaymentSubmission(
    id: id,
    groupId: groupId,
    ledgerEntryId: ledgerEntryId,
    memberId: memberId,
    method: method,
    reference: reference,
    note: note,
    submittedAt: submittedAt,
    reviewedByUserId: reviewedByUserId ?? this.reviewedByUserId,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    rejectionReason: rejectionReason ?? this.rejectionReason,
    rejectionNote: rejectionNote ?? this.rejectionNote,
  );
}

/// Mutable mock-only group store; replaced by the API-backed data source later.
class MockGroupStore {
  /// Creates a store seeded with the default mock group and demo membership.
  MockGroupStore({
    Map<String, MockGroupData>? groups,
    Map<String, String>? membershipByUserId,
    List<MockInvitation>? invitations,
    List<MockAuditEntry>? auditLog,
    List<MockPaymentSubmission>? submissions,
    List<MockApprovalRequest>? approvals,
    List<MockApprovalVote>? votes,
    List<MockReconciliation>? reconciliations,
  }) : groups = _copyGroups(groups ?? kMockGroups),
       membershipByUserId = Map<String, String>.of(
         membershipByUserId ?? const {'u-demo': 'g1'},
       ),
       invitations =
           (invitations ??
                   [
                     MockInvitation(
                       id: 'i1',
                       groupId: 'g1',
                       code: 'HIMA2345',
                       status: MockInvitationStatus.pending,
                       createdAt: DateTime(2026, 11, 1),
                       expiresAt: DateTime(2026, 12, 1),
                     ),
                   ])
               .map(_copyInvitation)
               .toList(),
       auditLog = List.of(auditLog ?? const []),
       submissions = (submissions ?? const [])
           .map(
             (submission) => MockPaymentSubmission(
               id: submission.id,
               groupId: submission.groupId,
               ledgerEntryId: submission.ledgerEntryId,
               memberId: submission.memberId,
               method: submission.method,
               reference: submission.reference,
               note: submission.note,
               submittedAt: submission.submittedAt,
               reviewedByUserId: submission.reviewedByUserId,
               reviewedAt: submission.reviewedAt,
               rejectionReason: submission.rejectionReason,
               rejectionNote: submission.rejectionNote,
             ),
           )
           .toList(),
       approvals = (approvals ?? const [])
           .map(
             (request) => MockApprovalRequest(
               id: request.id,
               groupId: request.groupId,
               kind: request.kind,
               requesterMemberId: request.requesterMemberId,
               title: request.title,
               payee: request.payee,
               description: request.description,
               amountPaisa: request.amountPaisa,
               createdAt: request.createdAt,
               eligibleMemberIds: Set.of(request.eligibleMemberIds),
               status: request.status,
               closedAt: request.closedAt,
               executedEntryId: request.executedEntryId,
             ),
           )
           .toList(),
       votes = (votes ?? const [])
           .map(
             (vote) => MockApprovalVote(
               requestId: vote.requestId,
               memberId: vote.memberId,
               approve: vote.approve,
               at: vote.at,
             ),
           )
           .toList(),
       reconciliations = List.of(reconciliations ?? const []);

  static Map<String, MockGroupData> _copyGroups(
    Map<String, MockGroupData> source,
  ) => Map<String, MockGroupData>.fromEntries(
    source.entries.map(
      (entry) => MapEntry(
        entry.key,
        MockGroupData(
          id: entry.value.id,
          name: entry.value.name,
          expectedPaisa: entry.value.expectedPaisa,
          dueDay: entry.value.dueDay,
          createdAt: entry.value.createdAt,
          roster: List.of(entry.value.roster),
          entries: List.of(entry.value.entries),
        ),
      ),
    ),
  );

  static MockInvitation _copyInvitation(MockInvitation invitation) =>
      MockInvitation(
        id: invitation.id,
        groupId: invitation.groupId,
        code: invitation.code,
        status: invitation.status,
        createdAt: invitation.createdAt,
        expiresAt: invitation.expiresAt,
      );

  /// Mutable group records keyed by group id.
  final Map<String, MockGroupData> groups;

  /// Membership keyed by authenticated user id.
  final Map<String, String> membershipByUserId;

  final List<MockInvitation> invitations;
  final List<MockAuditEntry> auditLog;

  /// Mutable payment submission metadata keyed by group and ledger entry.
  final List<MockPaymentSubmission> submissions;
  final List<MockApprovalRequest> approvals;
  final List<MockApprovalVote> votes;
  final List<MockReconciliation> reconciliations;

  int _groupCounter = 0;

  /// Returns a unique mock group identifier.
  String nextGroupId() {
    do {
      _groupCounter++;
    } while (groups.containsKey('g-$_groupCounter'));
    return 'g-$_groupCounter';
  }

  /// Adds [data] and records its owner membership.
  void addGroup(MockGroupData data, {required String ownerUserId}) {
    groups[data.id] = data;
    membershipByUserId[ownerUserId] = data.id;
  }
}
