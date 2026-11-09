import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/ledger_posting_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/mock/ledger_math.dart';
import '../../../../core/mock/ledger_posting.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/approval_exception.dart';
import '../../domain/approval_rules.dart';
import '../../domain/approval_validators.dart';
import '../../domain/entities/approval_request.dart';
import '../../domain/repositories/approvals_repository.dart';

/// Mock approval workflow backed by a shared [MockGroupStore].
class MockApprovalsRepository implements ApprovalsRepository {
  final Duration latency;
  final MockGroupStore store;
  final AuthUser? Function()? currentUser;
  final DateTime Function() _now;
  int _requestCounter = 0;

  MockApprovalsRepository({
    this.latency = const Duration(milliseconds: 400),
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
    this.currentUser,
    DateTime Function()? now,
  }) : store = _requireStore(store, groups),
       _now = now ?? DateTime.now;

  static MockGroupStore _requireStore(
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
  ) {
    if (store == null && groups != null) {
      throw ArgumentError(
        'Pass store: (a MockGroupStore) instead of groups: so repositories share '
        'one data set; a groups map would be copied.',
      );
    }
    final resolved = store ?? MockGroupStore();
    if (groups != null && !identical(groups, resolved.groups)) {
      throw ArgumentError('groups must be the same map as store.groups');
    }
    return resolved;
  }

  Future<void> _delay() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
  }

  ({MockGroupData group, MockRosterMember member, AuthUser user}) _authorize(
    String groupId,
  ) {
    final user = currentUser?.call();
    final group = store.groups[groupId];
    if (user == null || group == null) throw const GroupAccessException();
    final member = group.activeRoster
        .where((candidate) => candidate.userId == user.id)
        .firstOrNull;
    if (member == null) throw const GroupAccessException();
    return (group: group, member: member, user: user);
  }

  MockApprovalRequest _stored(String requestId, String groupId) {
    return store.approvals.firstWhere(
      (request) => request.id == requestId && request.groupId == groupId,
      orElse: () => throw const ApprovalException(ApprovalErrorCode.notFound),
    );
  }

  ApprovalStatus _status(MockApprovalRequest request) {
    if (request.status != MockApprovalStatus.open) {
      return _toDomainStatus(request.status);
    }
    if (!_now().isBefore(request.createdAt.add(const Duration(days: 7)))) {
      return ApprovalStatus.expired;
    }
    final votes = store.votes.where((vote) => vote.requestId == request.id);
    return _toDomainStatus(
      _toMockStatus(
        resolveOpenStatus(
          eligible: request.eligibleMemberIds.length,
          approvals: votes.where((vote) => vote.approve).length,
          rejections: votes.where((vote) => !vote.approve).length,
        ),
      ),
    );
  }

  ApprovalStatus _toDomainStatus(MockApprovalStatus status) => switch (status) {
    MockApprovalStatus.open => ApprovalStatus.open,
    MockApprovalStatus.approved => ApprovalStatus.approved,
    MockApprovalStatus.rejected => ApprovalStatus.rejected,
    MockApprovalStatus.cancelled => ApprovalStatus.cancelled,
    MockApprovalStatus.executed => ApprovalStatus.executed,
  };

  MockApprovalStatus _toMockStatus(ApprovalStatus status) => switch (status) {
    ApprovalStatus.open => MockApprovalStatus.open,
    ApprovalStatus.approved => MockApprovalStatus.approved,
    ApprovalStatus.rejected => MockApprovalStatus.rejected,
    ApprovalStatus.cancelled => MockApprovalStatus.cancelled,
    ApprovalStatus.executed => MockApprovalStatus.executed,
    ApprovalStatus.expired => MockApprovalStatus.open,
  };

  ApprovalRequest _toDomain(
    MockApprovalRequest request,
    MockRosterMember viewer,
  ) {
    final group = store.groups[request.groupId]!;
    final rawVotes = store.votes
        .where((vote) => vote.requestId == request.id)
        .toList();
    final votes = rawVotes
        .map(
          (vote) => ApprovalVoteRecord(
            memberId: vote.memberId,
            memberName: group.findMember(vote.memberId)?.name ?? 'Member',
            choice: vote.approve
                ? ApprovalVoteChoice.approve
                : ApprovalVoteChoice.reject,
            at: vote.at,
          ),
        )
        .toList();
    final my = rawVotes.where((vote) => vote.memberId == viewer.id).firstOrNull;
    final status = _status(request);
    return ApprovalRequest(
      id: request.id,
      kind: request.kind,
      title: request.title,
      payee: request.payee,
      description: request.description,
      amount: Money.paisa(request.amountPaisa),
      requesterMemberId: request.requesterMemberId,
      requesterName:
          group.findMember(request.requesterMemberId)?.name ?? 'Member',
      createdAt: request.createdAt,
      expiresAt: request.createdAt.add(const Duration(days: 7)),
      status: status,
      eligibleCount: request.eligibleMemberIds.length,
      approveCount: rawVotes.where((vote) => vote.approve).length,
      rejectCount: rawVotes.where((vote) => !vote.approve).length,
      votesNeeded: votesNeeded(request.eligibleMemberIds.length),
      votes: votes,
      myVote: my == null
          ? null
          : (my.approve
                ? ApprovalVoteChoice.approve
                : ApprovalVoteChoice.reject),
      isMine: request.requesterMemberId == viewer.id,
      canVote:
          status == ApprovalStatus.open &&
          request.eligibleMemberIds.contains(viewer.id) &&
          my == null,
      closedAt: request.closedAt,
      executedTransactionId: request.executedEntryId,
    );
  }

  void _audit({
    required String groupId,
    required String actor,
    required String action,
    required String field,
    required String before,
    required String after,
  }) {
    store.auditLog.add(
      MockAuditEntry(
        id: 'audit-${store.auditLog.length + 1}',
        groupId: groupId,
        actorUserId: actor,
        action: action,
        field: field,
        before: before,
        after: after,
        at: _now(),
      ),
    );
  }

  void _replace(MockApprovalRequest replacement) {
    final index = store.approvals.indexWhere(
      (item) => item.id == replacement.id,
    );
    store.approvals[index] = replacement;
  }

  @override
  Future<List<ApprovalRequest>> getApprovals({required String groupId}) async {
    await _delay();
    final authorized = _authorize(groupId);
    final result = store.approvals
        .where((request) => request.groupId == groupId)
        .map((request) => _toDomain(request, authorized.member))
        .toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  @override
  Future<ApprovalRequest?> getApproval({
    required String groupId,
    required String requestId,
  }) async {
    await _delay();
    final authorized = _authorize(groupId);
    final request = store.approvals
        .where((item) => item.id == requestId && item.groupId == groupId)
        .firstOrNull;
    return request == null ? null : _toDomain(request, authorized.member);
  }

  @override
  Future<ApprovalRequest> createApproval({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required String title,
    required String payee,
    String? description,
  }) async {
    await _delay();
    final authorized = _authorize(groupId);
    if ((kind != ActivityKind.withdrawal && kind != ActivityKind.expense) ||
        amount.paisa <= 0 ||
        amount.paisa > 1000000000 ||
        validateApprovalTitle(title) != null ||
        validateApprovalPayee(payee) != null ||
        validateApprovalDescription(description) != null) {
      throw const ApprovalException(ApprovalErrorCode.invalidInput);
    }
    final active = authorized.group.activeRoster;
    if (active.length < 2) {
      throw const ApprovalException(ApprovalErrorCode.notEnoughMembers);
    }
    final balance = authorized.group.entries
        .where((entry) => entry.status == PaymentStatus.verified)
        .fold(0, (total, entry) => total + signedPaisa(entry));
    if (amount.paisa > balance) {
      throw const ApprovalException(ApprovalErrorCode.insufficientBalance);
    }
    String id;
    do {
      _requestCounter++;
      id = 'approval-$_requestCounter';
    } while (store.approvals.any((request) => request.id == id));
    final request = MockApprovalRequest(
      id: id,
      groupId: groupId,
      kind: kind,
      requesterMemberId: authorized.member.id,
      title: title.trim(),
      payee: payee.trim(),
      description: description?.trim().isEmpty == true
          ? null
          : description?.trim(),
      amountPaisa: amount.paisa,
      createdAt: _now(),
      eligibleMemberIds: active
          .where((member) => member.id != authorized.member.id)
          .map((member) => member.id)
          .toSet(),
      status: MockApprovalStatus.open,
      closedAt: null,
      executedEntryId: null,
    );
    store.approvals.add(request);
    _audit(
      groupId: groupId,
      actor: authorized.user.id,
      action: 'approval.created',
      field: 'request:$id',
      before: 'none',
      after: '${kind.name}:${amount.paisa}',
    );
    return _toDomain(request, authorized.member);
  }

  @override
  Future<ApprovalRequest> vote({
    required String groupId,
    required String requestId,
    required ApprovalVoteChoice choice,
  }) async {
    await _delay();
    final authorized = _authorize(groupId);
    final request = _stored(requestId, groupId);
    final status = _status(request);
    if (status != ApprovalStatus.open) {
      throw const ApprovalException(ApprovalErrorCode.notOpen);
    }
    if (request.requesterMemberId == authorized.member.id) {
      throw const ApprovalException(ApprovalErrorCode.ownRequest);
    }
    if (!request.eligibleMemberIds.contains(authorized.member.id)) {
      throw const ApprovalException(ApprovalErrorCode.notEligible);
    }
    if (store.votes.any(
      (vote) =>
          vote.requestId == requestId && vote.memberId == authorized.member.id,
    )) {
      throw const ApprovalException(ApprovalErrorCode.alreadyVoted);
    }
    store.votes.add(
      MockApprovalVote(
        requestId: requestId,
        memberId: authorized.member.id,
        approve: choice == ApprovalVoteChoice.approve,
        at: _now(),
      ),
    );
    final votes = store.votes.where((vote) => vote.requestId == requestId);
    final result = _toMockStatus(
      resolveOpenStatus(
        eligible: request.eligibleMemberIds.length,
        approvals: votes.where((vote) => vote.approve).length,
        rejections: votes.where((vote) => !vote.approve).length,
      ),
    );
    _audit(
      groupId: groupId,
      actor: authorized.user.id,
      action: 'approval.voted',
      field: 'request:$requestId',
      before: 'open',
      after: choice.name,
    );
    if (result != MockApprovalStatus.open) {
      _replace(request.copyWith(status: result, closedAt: _now()));
      _audit(
        groupId: groupId,
        actor: authorized.user.id,
        action: 'approval.decided',
        field: 'request:$requestId',
        before: 'open',
        after: result.name,
      );
    }
    return _toDomain(_stored(requestId, groupId), authorized.member);
  }

  @override
  Future<ApprovalRequest> cancelApproval({
    required String groupId,
    required String requestId,
  }) async {
    await _delay();
    final authorized = _authorize(groupId);
    final request = _stored(requestId, groupId);
    if (_status(request) != ApprovalStatus.open) {
      throw const ApprovalException(ApprovalErrorCode.notOpen);
    }
    if (request.requesterMemberId != authorized.member.id) {
      throw const ApprovalException(ApprovalErrorCode.notEligible);
    }
    _replace(
      request.copyWith(status: MockApprovalStatus.cancelled, closedAt: _now()),
    );
    return _toDomain(_stored(requestId, groupId), authorized.member);
  }

  @override
  Future<ApprovalRequest> executeApproval({
    required String groupId,
    required String requestId,
    PaymentMethod? method,
  }) async {
    await _delay();
    final authorized = _authorize(groupId);
    if (!authorized.member.roles.contains(GroupRole.treasurer)) {
      throw const PermissionDeniedException();
    }
    final request = _stored(requestId, groupId);
    if (request.status == MockApprovalStatus.executed) {
      throw const ApprovalException(ApprovalErrorCode.alreadyExecuted);
    }
    if (_status(request) != ApprovalStatus.approved) {
      throw const ApprovalException(ApprovalErrorCode.notApproved);
    }
    if (request.requesterMemberId == authorized.member.id &&
        authorized.group.activeRoster
                .where((member) => member.roles.contains(GroupRole.treasurer))
                .length >
            1) {
      throw const ApprovalException(ApprovalErrorCode.ownRequest);
    }
    final description = request.description;
    var note = 'Payee: ${request.payee}';
    if (description != null && description.isNotEmpty) {
      note = '$note; $description';
    }
    if (note.length > 200) note = note.substring(0, 200);
    late final MockLedgerEntry entry;
    try {
      entry = postVerifiedEntry(
        store: store,
        groupId: groupId,
        kind: request.kind,
        magnitudePaisa: request.amountPaisa,
        occurredAt: _now(),
        title: request.title,
        note: note,
        method: method,
        actorUserId: authorized.user.id,
        auditAction: 'approval.executed',
        auditField: 'request:$requestId',
        auditBefore: 'approved',
        auditAfter: 'executed:pending',
      );
    } on LedgerPostingException catch (error) {
      if (error.code == LedgerPostingErrorCode.insufficientBalance) {
        throw const ApprovalException(ApprovalErrorCode.insufficientBalance);
      }
      rethrow;
    }
    _replace(
      request.copyWith(
        status: MockApprovalStatus.executed,
        closedAt: _now(),
        executedEntryId: entry.id,
      ),
    );
    final audit = store.auditLog.last;
    store.auditLog[store.auditLog.length - 1] = MockAuditEntry(
      id: audit.id,
      groupId: audit.groupId,
      actorUserId: audit.actorUserId,
      action: audit.action,
      field: audit.field,
      before: audit.before,
      after: 'executed:${entry.id}',
      at: audit.at,
    );
    return _toDomain(_stored(requestId, groupId), authorized.member);
  }
}
