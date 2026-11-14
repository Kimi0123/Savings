import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/approval_exception.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';

MockGroupStore _store() {
  final roster = kMockRoster
      .map(
        (member) => switch (member.id) {
          'm2' => member.copyWith(roles: const {GroupRole.member}).copyWith(),
          _ => member,
        },
      )
      .toList();
  roster[1] = MockRosterMember(
    id: roster[1].id,
    name: roster[1].name,
    roles: roster[1].roles,
    joinedAt: roster[1].joinedAt,
    expectedPaisa: roster[1].expectedPaisa,
    userId: 'u-sita',
  );
  roster[2] = MockRosterMember(
    id: roster[2].id,
    name: roster[2].name,
    roles: roster[2].roles,
    joinedAt: roster[2].joinedAt,
    expectedPaisa: roster[2].expectedPaisa,
    userId: 'u-ram',
  );
  roster[3] = MockRosterMember(
    id: roster[3].id,
    name: roster[3].name,
    roles: roster[3].roles,
    joinedAt: roster[3].joinedAt,
    expectedPaisa: roster[3].expectedPaisa,
    userId: 'u-hari',
  );
  return MockGroupStore(
    groups: {
      ...kMockGroups,
      'g1': MockGroupData(
        id: 'g1',
        name: 'Himalayan Crew',
        expectedPaisa: 70000,
        dueDay: 5,
        createdAt: DateTime(2026, 9, 1),
        roster: roster,
        entries: kMockDefaultEntries,
      ),
    },
  );
}

AuthUser _user(String id, String name) =>
    AuthUser(id: id, name: name, email: '$id@example.com', groupId: 'g1');

void main() {
  test('validates creation boundaries without changing state', () async {
    for (final invalid
        in <
          ({
            ActivityKind kind,
            Money amount,
            String title,
            String payee,
            String? description,
          })
        >[
          (
            kind: ActivityKind.contribution,
            amount: Money.rupees(1),
            title: 'Valid',
            payee: 'Payee',
            description: null,
          ),
          (
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            title: 'Valid',
            payee: 'Payee',
            description: null,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(1),
            title: 'x',
            payee: 'Payee',
            description: null,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(1),
            title: 'x' * 61,
            payee: 'Payee',
            description: null,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(1),
            title: 'Valid',
            payee: 'x',
            description: null,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(1),
            title: 'Valid',
            payee: 'x' * 61,
            description: null,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(1),
            title: 'Valid',
            payee: 'Payee',
            description: 'x' * 301,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(0),
            title: 'Valid',
            payee: 'Payee',
            description: null,
          ),
          (
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(10000001),
            title: 'Valid',
            payee: 'Payee',
            description: null,
          ),
        ]) {
      final store = _store();
      final repo = MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => _user('u-sita', 'Sita'),
        now: () => DateTime(2026, 11, 9),
      );
      expect(
        () => repo.createApproval(
          groupId: 'g1',
          kind: invalid.kind,
          amount: invalid.amount,
          title: invalid.title,
          payee: invalid.payee,
          description: invalid.description,
        ),
        throwsA(
          isA<ApprovalException>().having(
            (error) => error.code,
            'code',
            ApprovalErrorCode.invalidInput,
          ),
        ),
      );
      expect(store.approvals, isEmpty);
      expect(store.auditLog, isEmpty);
    }
  });

  test(
    'snapshots voters and resolves quorum for four eligible members',
    () async {
      final store = _store();
      store.groups['g1']!.roster.add(
        MockRosterMember(
          id: 'm5',
          name: 'New',
          roles: {GroupRole.member},
          joinedAt: DateTime(2026, 11, 9),
          expectedPaisa: 70000,
          userId: 'u-new',
        ),
      );
      final request =
          await MockApprovalsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: () => _user('u-sita', 'Sita'),
            now: () => DateTime(2026, 11, 9),
          ).createApproval(
            groupId: 'g1',
            kind: ActivityKind.withdrawal,
            amount: Money.rupees(100),
            title: 'Snapshot',
            payee: 'Payee',
          );
      expect(request.eligibleCount, 4);
      expect(request.votesNeeded, 3);
      expect(request.canVote, isFalse);
      final ram = MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => _user('u-ram', 'Ram'),
        now: () => DateTime(2026, 11, 9),
      );
      await ram.vote(
        groupId: 'g1',
        requestId: request.id,
        choice: ApprovalVoteChoice.approve,
      );
      final detail = await ram.getApproval(
        groupId: 'g1',
        requestId: request.id,
      );
      expect(detail?.approveCount, 1);
      expect(detail?.status, ApprovalStatus.open);
    },
  );

  test('expiry is read-time only and cancellation is requester-only', () async {
    final store = _store();
    var now = DateTime(2026, 11, 9);
    final repo = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => _user('u-sita', 'Sita'),
      now: () => now,
    );
    final request = await repo.createApproval(
      groupId: 'g1',
      kind: ActivityKind.withdrawal,
      amount: Money.rupees(100),
      title: 'Expiry',
      payee: 'Payee',
    );
    now = now.add(const Duration(days: 7));
    expect(
      (await repo.getApproval(groupId: 'g1', requestId: request.id))?.status,
      ApprovalStatus.expired,
    );
    expect(store.approvals.single.status, MockApprovalStatus.open);
    expect(
      () => repo.cancelApproval(groupId: 'g1', requestId: request.id),
      throwsA(
        isA<ApprovalException>().having(
          (error) => error.code,
          'code',
          ApprovalErrorCode.notOpen,
        ),
      ),
    );
    expect(
      () => repo.getApprovals(groupId: 'g2'),
      throwsA(isA<GroupAccessException>()),
    );
  });

  test(
    'execution posts the request amount and protects authorization',
    () async {
      final store = _store();
      final requester = _user('u-sita', 'Sita');
      final create = MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => requester,
        now: () => DateTime(2026, 11, 9),
      );
      final request = await create.createApproval(
        groupId: 'g1',
        kind: ActivityKind.expense,
        amount: Money.rupees(2000),
        title: 'Dinner',
        payee: 'Everest Trek Co',
      );
      for (final voter in ['u-ram', 'u-hari']) {
        await MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => _user(voter, voter),
          now: () => DateTime(2026, 11, 9),
        ).vote(
          groupId: 'g1',
          requestId: request.id,
          choice: ApprovalVoteChoice.approve,
        );
      }
      final executed =
          await MockApprovalsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: () => _user('u-demo', 'Nirvan'),
            now: () => DateTime(2026, 11, 9),
          ).executeApproval(
            groupId: 'g1',
            requestId: request.id,
            method: PaymentMethod.cash,
          );
      expect(executed.status, ApprovalStatus.executed);
      expect(store.groups['g1']!.entries.last.kind, ActivityKind.expense);
      expect(
        store.groups['g1']!.entries.last.note,
        contains('Payee: Everest Trek Co'),
      );
      expect(
        signedPaisa(store.groups['g1']!.entries.last),
        Money.rupees(-2000).paisa,
      );
      expect(
        store.auditLog.last.after,
        'executed:${store.groups['g1']!.entries.last.id}',
      );
      expect(
        () => MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => requester,
          now: () => DateTime(2026, 11, 9),
        ).executeApproval(groupId: 'g1', requestId: request.id),
        throwsA(isA<PermissionDeniedException>()),
      );
    },
  );

  test(
    'creates, votes, and executes a withdrawal through shared store',
    () async {
      final store = _store();
      var viewer = _user('u-sita', 'Sita');
      MockApprovalsRepository repo() => MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => viewer,
        now: () => DateTime(2026, 11, 9),
      );
      final request = await repo().createApproval(
        groupId: 'g1',
        kind: ActivityKind.withdrawal,
        amount: Money.rupees(2000),
        title: 'Trek permits',
        payee: 'Everest Trek Co',
      );
      expect(request.status, ApprovalStatus.open);
      expect(request.eligibleCount, 3);
      expect(request.votesNeeded, 2);
      expect(request.isMine, isTrue);
      expect(request.canVote, isFalse);

      viewer = _user('u-ram', 'Ram');
      await repo().vote(
        groupId: 'g1',
        requestId: request.id,
        choice: ApprovalVoteChoice.approve,
      );
      viewer = _user('u-hari', 'Hari');
      final approved = await repo().vote(
        groupId: 'g1',
        requestId: request.id,
        choice: ApprovalVoteChoice.approve,
      );
      expect(approved.status, ApprovalStatus.approved);

      viewer = _user('u-demo', 'Nirvan');
      final executed = await repo().executeApproval(
        groupId: 'g1',
        requestId: request.id,
      );
      expect(executed.status, ApprovalStatus.executed);
      expect(executed.executedTransactionId, isNotNull);
      expect(store.groups['g1']!.entries.last.kind, ActivityKind.withdrawal);
      expect(store.groups['g1']!.entries.last.magnitudePaisa, 200000);
      expect(store.auditLog.map((entry) => entry.action), [
        'approval.created',
        'approval.voted',
        'approval.voted',
        'approval.decided',
        'approval.executed',
      ]);
      expect(
        store.auditLog.last.after,
        'executed:${executed.executedTransactionId}',
      );
      expect(
        store.auditLog.where((entry) => entry.after == 'executed:pending'),
        isEmpty,
      );
    },
  );

  test(
    'enforces access, own request, and insufficient balance rules',
    () async {
      final store = _store();
      final repo = MockApprovalsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => _user('u-sita', 'Sita'),
        now: () => DateTime(2026, 11, 9),
      );
      expect(
        () => repo.createApproval(
          groupId: 'g1',
          kind: ActivityKind.expense,
          amount: Money.rupees(7301),
          title: 'Too much',
          payee: 'Payee',
        ),
        throwsA(
          isA<ApprovalException>().having(
            (error) => error.code,
            'code',
            ApprovalErrorCode.insufficientBalance,
          ),
        ),
      );
      final request = await repo.createApproval(
        groupId: 'g1',
        kind: ActivityKind.expense,
        amount: Money.rupees(100),
        title: 'Small expense',
        payee: 'Payee',
      );
      expect(
        () => repo.vote(
          groupId: 'g1',
          requestId: request.id,
          choice: ApprovalVoteChoice.approve,
        ),
        throwsA(
          isA<ApprovalException>().having(
            (error) => error.code,
            'code',
            ApprovalErrorCode.ownRequest,
          ),
        ),
      );
      final detached = MockGroupStore();
      expect(
        () => MockApprovalsRepository(store: detached, groups: store.groups),
        throwsArgumentError,
      );
    },
  );

  test('cancelling appends one immutable audit entry', () async {
    final store = _store();
    final repo = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => _user('u-sita', 'Sita'),
      now: () => DateTime(2026, 11, 9),
    );
    final request = await repo.createApproval(
      groupId: 'g1',
      kind: ActivityKind.withdrawal,
      amount: Money.rupees(100),
      title: 'Cancel me',
      payee: 'Payee',
    );
    final before = store.auditLog.map((entry) => entry).toList();
    await repo.cancelApproval(groupId: 'g1', requestId: request.id);
    expect(store.auditLog.length, before.length + 1);
    expect(store.auditLog.take(before.length).toList(), before);
    final audit = store.auditLog.last;
    expect(audit.action, 'approval.cancelled');
    expect(audit.actorUserId, 'u-sita');
    expect(audit.field, 'request:${request.id}');
    expect(audit.before, 'open');
    expect(audit.after, 'cancelled');
  });
}
