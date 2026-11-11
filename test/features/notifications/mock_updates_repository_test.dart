import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/constants/app_constants.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

void main() {
  AuthUser makeUser(String userId, {String groupId = 'g1'}) => AuthUser(
    id: userId,
    name: 'User $userId',
    email: '$userId@example.com',
    groupId: groupId,
  );

  MockGroupStore createTestStore({
    List<MockApprovalRequest>? approvals,
    List<MockApprovalVote>? votes,
    List<MockReconciliation>? reconciliations,
    List<MockPaymentSubmission>? submissions,
    List<MockLedgerEntry>? additionalEntries,
  }) {
    final baseGroup = kMockGroups['g1']!;
    MockRosterMember withUser(MockRosterMember m, String userId) =>
        MockRosterMember(
          id: m.id,
          name: m.name,
          roles: m.roles,
          joinedAt: m.joinedAt,
          expectedPaisa: m.expectedPaisa,
          userId: userId,
          leftAt: m.leftAt,
        );

    final customRoster = [
      baseGroup.roster[0], // m1, Nirvan (owner/treasurer), userId: 'u-demo'
      withUser(baseGroup.roster[1], 'u-sita'), // m2, Sita (member)
      withUser(baseGroup.roster[2], 'u-ram'), // m3, Ram (member)
      withUser(baseGroup.roster[3], 'u-hari'), // m4, Hari (member)
    ];
    final entries = List<MockLedgerEntry>.of(baseGroup.entries);
    if (additionalEntries != null) {
      entries.addAll(additionalEntries);
    }
    return MockGroupStore(
      groups: {
        'g1': MockGroupData(
          id: 'g1',
          name: baseGroup.name,
          expectedPaisa: baseGroup.expectedPaisa,
          dueDay: baseGroup.dueDay,
          createdAt: baseGroup.createdAt,
          roster: customRoster,
          entries: entries,
        ),
      },
      approvals: approvals,
      votes: votes,
      reconciliations: reconciliations,
      submissions: submissions,
    );
  }

  group('MockUpdatesRepository - Access and empty state', () {
    test('unknown group throws GroupAccessException', () async {
      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        currentUser: () => makeUser('u-demo'),
      );
      expect(
        () => repo.getUpdates(groupId: 'unknown-group'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test(
      'foreign group (user groupId != requested groupId) throws GroupAccessException',
      () async {
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          currentUser: () => makeUser('u-demo', groupId: 'g2'),
        );
        expect(
          () => repo.getUpdates(groupId: 'g1'),
          throwsA(isA<GroupAccessException>()),
        );
      },
    );

    test(
      'removed member (leftAt != null) throws GroupAccessException',
      () async {
        final store = MockGroupStore(
          groups: {
            'g1': MockGroupData(
              id: 'g1',
              name: 'Group 1',
              dueDay: 5,
              expectedPaisa: 70000,
              createdAt: DateTime(2026, 1, 1),
              roster: [
                MockRosterMember(
                  id: 'm-left',
                  userId: 'u-left',
                  name: 'Former Member',
                  roles: const {GroupRole.member},
                  joinedAt: DateTime(2026, 1, 1),
                  leftAt: DateTime(2026, 6, 1),
                  expectedPaisa: 70000,
                ),
              ],
              entries: [],
            ),
          },
        );
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-left'),
        );
        expect(
          () => repo.getUpdates(groupId: 'g1'),
          throwsA(isA<GroupAccessException>()),
        );
      },
    );

    test('empty group with active member returns empty list', () async {
      final store = MockGroupStore(
        groups: {
          'g-empty': MockGroupData(
            id: 'g-empty',
            name: 'Empty Group',
            dueDay: 5,
            expectedPaisa: 70000,
            createdAt: DateTime(2026, 1, 1),
            roster: [
              MockRosterMember(
                id: 'm-empty',
                userId: 'u-empty',
                name: 'Alone Member',
                roles: const {GroupRole.member},
                joinedAt: DateTime(
                  2026,
                  12,
                  1,
                ), // Joined in future period relative to clock
                expectedPaisa: 70000,
              ),
            ],
            entries: [],
          ),
        },
      );
      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        now: () => DateTime(2026, 11, 10),
        currentUser: () => makeUser('u-empty', groupId: 'g-empty'),
      );
      final items = await repo.getUpdates(groupId: 'g-empty');
      expect(items, isEmpty);
    });
  });

  group('MockUpdatesRepository - Member own payments', () {
    test(
      'verified payment creates pay-<id>-verified item with target',
      () async {
        final store = createTestStore();
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () =>
              makeUser('u-demo'), // m1 (Nirvan) has verified e11, e05, e01
        );
        final items = await repo.getUpdates(groupId: 'g1');
        final verifiedItem = items.firstWhere(
          (e) => e.id == 'pay-e11-verified',
        );

        expect(verifiedItem.kind, equals(UpdateKind.paymentVerification));
        expect(verifiedItem.title, equals('Payment verified'));
        expect(verifiedItem.body, contains('NPR 700'));
        expect(verifiedItem.body, contains('was verified'));
        expect(verifiedItem.target, equals(const UpdateTarget.payments()));
      },
    );

    test(
      'pending payment creates pay-<id>-pending item with disclaimer',
      () async {
        final store = createTestStore();
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-hari'), // m4 (Hari) has e14 pending
        );
        final items = await repo.getUpdates(groupId: 'g1');
        final pendingItem = items.firstWhere((e) => e.id == 'pay-e14-pending');

        expect(pendingItem.kind, equals(UpdateKind.paymentVerification));
        expect(pendingItem.title, equals('Payment awaiting verification'));
        expect(pendingItem.body, contains('is pending verification'));
        expect(
          pendingItem.body,
          contains('It is not included in the verified balance.'),
        );
        expect(pendingItem.target, equals(const UpdateTarget.payments()));
      },
    );

    test('rejected payment displays specific rejection reason', () async {
      final rejectedEntry = MockLedgerEntry(
        id: 'e-rej',
        kind: ActivityKind.contribution,
        title: 'Hari contribution',
        memberId: 'm4',
        magnitudePaisa: 70000,
        occurredAt: DateTime(2026, 11, 4),
        periodMonth: DateTime(2026, 11, 1),
        status: PaymentStatus.rejected,
      );
      final submission = MockPaymentSubmission(
        id: 'sub-rej',
        groupId: 'g1',
        ledgerEntryId: 'e-rej',
        memberId: 'm4',
        method: null,
        reference: 'TXN-998877',
        note: 'My payment',
        submittedAt: DateTime(2026, 11, 4),
        reviewedByUserId: 'u-demo',
        reviewedAt: DateTime(2026, 11, 4, 12),
        rejectionReason: MockRejectionReason.wrongAmount,
      );

      final store = createTestStore(
        additionalEntries: [rejectedEntry],
        submissions: [submission],
      );

      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => makeUser('u-hari'),
      );
      final items = await repo.getUpdates(groupId: 'g1');
      final rejItem = items.firstWhere((e) => e.id == 'pay-e-rej-rejected');

      expect(rejItem.title, equals('Payment rejected'));
      expect(rejItem.body, contains('was rejected: Wrong amount.'));
      expect(rejItem.target, equals(const UpdateTarget.payments()));
    });
  });

  group('MockUpdatesRepository - Privacy and reference masking', () {
    test(
      'references (full or masked) NEVER appear in update title or body',
      () async {
        final submission = MockPaymentSubmission(
          id: 'sub-secret',
          groupId: 'g1',
          ledgerEntryId: 'e14',
          memberId: 'm4',
          method: null,
          reference: 'SECRET-REF-123456',
          note: null,
          submittedAt: DateTime(2026, 11, 4),
        );
        final store = createTestStore(submissions: [submission]);
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-hari'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        for (final item in items) {
          expect(item.title, isNot(contains('SECRET-REF')));
          expect(item.body, isNot(contains('SECRET-REF')));
          expect(item.title, isNot(contains('•••')));
          expect(item.body, isNot(contains('•••')));
        }
      },
    );

    test(
      'ordinary member never sees other members pending payments or amounts',
      () async {
        final store = createTestStore();
        // Sita (m2, u-sita) has paid e12 (verified); Hari (m4) has e14 pending
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-sita'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        expect(items.any((e) => e.id == 'pay-e14-pending'), isFalse);
        expect(items.any((e) => e.id == 'treasurer-pending-payments'), isFalse);
      },
    );
  });

  group('MockUpdatesRepository - Due date reminder', () {
    test(
      'reminder appears for obligated unpaid/pending member in current period',
      () async {
        final store = createTestStore();
        // Hari (m4, u-hari) has e14 pending (not verified) for November 2026
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          now: () => DateTime(2026, 11, 6),
          currentUser: () => makeUser('u-hari'),
        );
        final items = await repo.getUpdates(groupId: 'g1');
        final dueItem = items.firstWhere((e) => e.id == 'due-2026-11');

        expect(dueItem.kind, equals(UpdateKind.reminder));
        expect(dueItem.title, equals('Contributions due 5 Nov'));
        expect(
          dueItem.body,
          equals('November contributions are due on 5 Nov.'),
        );
        expect(dueItem.target, equals(const UpdateTarget.contributions()));
      },
    );

    test(
      'reminder does NOT appear if member is verified for the current period',
      () async {
        final store = createTestStore();
        // Nirvan (m1, u-demo) has verified payment e11 for November 2026
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          now: () => DateTime(2026, 11, 6),
          currentUser: () => makeUser('u-demo'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        expect(items.any((e) => e.id == 'due-2026-11'), isFalse);
      },
    );

    test(
      'advancing the clock to December moves due reminder to December',
      () async {
        final store = createTestStore();
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          now: () => DateTime(2026, 12, 2),
          currentUser: () => makeUser('u-sita'),
        );
        final items = await repo.getUpdates(groupId: 'g1');
        final dueItem = items.firstWhere((e) => e.id == 'due-2026-12');

        expect(dueItem.title, equals('Contributions due 5 Dec'));
        expect(
          dueItem.body,
          equals('December contributions are due on 5 Dec.'),
        );
      },
    );
  });

  group('MockUpdatesRepository - Approvals', () {
    test('eligible voter who has not voted sees Vote needed update', () async {
      final req = MockApprovalRequest(
        id: 'apr-1',
        groupId: 'g1',
        kind: ActivityKind.expense,
        requesterMemberId: 'm1',
        title: 'Trail snacks',
        payee: 'Store',
        description: 'Snacks for hike',
        amountPaisa: 150000,
        createdAt: DateTime(2026, 11, 5),
        eligibleMemberIds: {'m2', 'm4'},
        status: MockApprovalStatus.open,
        closedAt: null,
        executedEntryId: null,
      );
      final store = createTestStore(approvals: [req]);

      // m4 (Hari) is eligible and has not voted
      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        now: () => DateTime(2026, 11, 6),
        currentUser: () => makeUser('u-hari'),
      );
      final items = await repo.getUpdates(groupId: 'g1');
      final voteItem = items.firstWhere((e) => e.id == 'appr-apr-1-needs-vote');

      expect(voteItem.kind, equals(UpdateKind.approval));
      expect(voteItem.title, equals('Vote needed: Trail snacks'));
      expect(voteItem.body, contains('needs your vote'));
      expect(
        voteItem.target,
        equals(const UpdateTarget.approvalDetail('apr-1')),
      );
    });

    test(
      'after voter votes, Vote needed item disappears for that voter',
      () async {
        final req = MockApprovalRequest(
          id: 'apr-1',
          groupId: 'g1',
          kind: ActivityKind.expense,
          requesterMemberId: 'm1',
          title: 'Trail snacks',
          payee: 'Store',
          description: null,
          amountPaisa: 150000,
          createdAt: DateTime(2026, 11, 5),
          eligibleMemberIds: {'m2', 'm4'},
          status: MockApprovalStatus.open,
          closedAt: null,
          executedEntryId: null,
        );
        final vote = MockApprovalVote(
          requestId: 'apr-1',
          memberId: 'm4',
          approve: true,
          at: DateTime(2026, 11, 5, 14),
        );
        final store = createTestStore(approvals: [req], votes: [vote]);

        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          now: () => DateTime(2026, 11, 6),
          currentUser: () => makeUser('u-hari'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        expect(items.any((e) => e.id == 'appr-apr-1-needs-vote'), isFalse);
      },
    );

    test('non-eligible member does NOT see Vote needed item', () async {
      final req = MockApprovalRequest(
        id: 'apr-1',
        groupId: 'g1',
        kind: ActivityKind.expense,
        requesterMemberId: 'm1',
        title: 'Trail snacks',
        payee: 'Store',
        description: null,
        amountPaisa: 150000,
        createdAt: DateTime(2026, 11, 5),
        eligibleMemberIds: {'m2'}, // Only m2 is eligible
        status: MockApprovalStatus.open,
        closedAt: null,
        executedEntryId: null,
      );
      final store = createTestStore(approvals: [req]);

      // m4 (Hari) is not eligible
      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        now: () => DateTime(2026, 11, 6),
        currentUser: () => makeUser('u-hari'),
      );
      final items = await repo.getUpdates(groupId: 'g1');

      expect(items.any((e) => e.id == 'appr-apr-1-needs-vote'), isFalse);
    });

    test(
      'requester sees decision (approved / rejected / executed / expired)',
      () async {
        final approvedReq = MockApprovalRequest(
          id: 'apr-app',
          groupId: 'g1',
          kind: ActivityKind.expense,
          requesterMemberId: 'm4',
          title: 'First Aid Kit',
          payee: 'Pharmacy',
          description: null,
          amountPaisa: 80000,
          createdAt: DateTime(2026, 11, 2),
          eligibleMemberIds: {'m1', 'm2'},
          status: MockApprovalStatus.approved,
          closedAt: DateTime(2026, 11, 3),
          executedEntryId: null,
        );
        final rejectedReq = MockApprovalRequest(
          id: 'apr-rej',
          groupId: 'g1',
          kind: ActivityKind.expense,
          requesterMemberId: 'm4',
          title: 'Drone',
          payee: 'Tech Store',
          description: null,
          amountPaisa: 5000000,
          createdAt: DateTime(2026, 11, 2),
          eligibleMemberIds: {'m1', 'm2'},
          status: MockApprovalStatus.rejected,
          closedAt: DateTime(2026, 11, 3),
          executedEntryId: null,
        );
        final executedReq = MockApprovalRequest(
          id: 'apr-exec',
          groupId: 'g1',
          kind: ActivityKind.expense,
          requesterMemberId: 'm4',
          title: 'Tents',
          payee: 'Camp Store',
          description: null,
          amountPaisa: 200000,
          createdAt: DateTime(2026, 10, 15),
          eligibleMemberIds: {'m1', 'm2'},
          status: MockApprovalStatus.executed,
          closedAt: DateTime(2026, 10, 16),
          executedEntryId: 'e-exec',
        );
        final expiredReq = MockApprovalRequest(
          id: 'apr-exp',
          groupId: 'g1',
          kind: ActivityKind.expense,
          requesterMemberId: 'm4',
          title: 'Old Request',
          payee: 'Vendor',
          description: null,
          amountPaisa: 100000,
          createdAt: DateTime(2026, 10, 1),
          eligibleMemberIds: {'m1', 'm2'},
          status: MockApprovalStatus.open,
          closedAt: null,
          executedEntryId: null,
        );

        final store = createTestStore(
          approvals: [approvedReq, rejectedReq, executedReq, expiredReq],
        );

        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          now: () => DateTime(2026, 11, 6),
          currentUser: () => makeUser('u-hari'), // m4 is requester
        );
        final items = await repo.getUpdates(groupId: 'g1');

        expect(items.any((e) => e.id == 'appr-apr-app-approved'), isTrue);
        expect(items.any((e) => e.id == 'appr-apr-rej-rejected'), isTrue);
        expect(items.any((e) => e.id == 'appr-apr-exec-executed'), isTrue);
        expect(items.any((e) => e.id == 'appr-apr-exp-expired'), isTrue);

        // Non-requester (e.g. Sita m2) does NOT see requester updates
        final nonRequesterRepo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          now: () => DateTime(2026, 11, 6),
          currentUser: () => makeUser('u-sita'),
        );
        final nonReqItems = await nonRequesterRepo.getUpdates(groupId: 'g1');
        expect(
          nonReqItems.any((e) => e.id == 'appr-apr-app-approved'),
          isFalse,
        );
        expect(
          nonReqItems.any((e) => e.id == 'appr-apr-rej-rejected'),
          isFalse,
        );
        expect(
          nonReqItems.any((e) => e.id == 'appr-apr-exec-executed'),
          isFalse,
        );
        expect(nonReqItems.any((e) => e.id == 'appr-apr-exp-expired'), isFalse);
      },
    );
  });

  group('MockUpdatesRepository - Reconciliations', () {
    test('all active members see matched reconciliation', () async {
      final rec = MockReconciliation(
        id: 'rec-1',
        groupId: 'g1',
        statementDate: DateTime(2026, 11, 1),
        bankBalancePaisa: 530000,
        recordedBalancePaisa: 530000,
        differencePaisa: 0,
        note: 'All good',
        recordedByUserId: 'u-demo',
        recordedAt: DateTime(2026, 11, 2),
      );
      final store = createTestStore(reconciliations: [rec]);

      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => makeUser('u-sita'), // ordinary member
      );
      final items = await repo.getUpdates(groupId: 'g1');
      final recItem = items.firstWhere((e) => e.id == 'rec-rec-1');

      expect(recItem.kind, equals(UpdateKind.reconciliation));
      expect(recItem.title, equals('Bank reconciliation matched'));
      expect(
        recItem.body,
        equals('Reconciliation for 1 Nov 2026 matched the recorded balance.'),
      );
      expect(recItem.target, equals(const UpdateTarget.reconciliation()));
    });

    test(
      'mismatch wording matches reports screens (bank is higher / bank is lower)',
      () async {
        final recHigher = MockReconciliation(
          id: 'rec-high',
          groupId: 'g1',
          statementDate: DateTime(2026, 11, 1),
          bankBalancePaisa: 550000,
          recordedBalancePaisa: 530000,
          differencePaisa: 20000, // +200 NPR
          note: null,
          recordedByUserId: 'u-demo',
          recordedAt: DateTime(2026, 11, 2),
        );
        final recLower = MockReconciliation(
          id: 'rec-low',
          groupId: 'g1',
          statementDate: DateTime(2026, 11, 1),
          bankBalancePaisa: 500000,
          recordedBalancePaisa: 530000,
          differencePaisa: -30000, // -300 NPR
          note: null,
          recordedByUserId: 'u-demo',
          recordedAt: DateTime(2026, 11, 2),
        );
        final store = createTestStore(reconciliations: [recHigher, recLower]);

        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-sita'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        final highItem = items.firstWhere((e) => e.id == 'rec-rec-high');
        expect(highItem.title, equals('Bank reconciliation mismatch'));
        expect(highItem.body, contains('(bank is higher)'));

        final lowItem = items.firstWhere((e) => e.id == 'rec-rec-low');
        expect(lowItem.title, equals('Bank reconciliation mismatch'));
        expect(lowItem.body, contains('(bank is lower)'));
      },
    );
  });

  group('MockUpdatesRepository - Treasurer queue and separation of duties', () {
    test('treasurer sees Payments awaiting verification item', () async {
      final store = createTestStore(); // Has e14 pending by Hari (m4)
      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => makeUser('u-demo'), // m1 is treasurer
      );
      final items = await repo.getUpdates(groupId: 'g1');
      final tItem = items.firstWhere(
        (e) => e.id == 'treasurer-pending-payments',
      );

      expect(tItem.kind, equals(UpdateKind.paymentVerification));
      expect(tItem.title, equals('Payments awaiting verification'));
      expect(tItem.body, equals('1 payment is awaiting verification.'));
      expect(tItem.target, equals(const UpdateTarget.verifyPayments()));
    });

    test(
      'separation-of-duties: treasurer excludes own payment when another treasurer exists',
      () async {
        // Create a store where both m1 (Aarav, u-demo) and m2 (Priya, u-priya) are treasurers.
        // If Aarav submits a pending payment, Aarav cannot review it; only Priya can.
        final aaravPending = MockLedgerEntry(
          id: 'e-aarav-pending',
          kind: ActivityKind.contribution,
          title: 'Aarav contribution',
          memberId: 'm1',
          magnitudePaisa: 70000,
          occurredAt: DateTime(2026, 11, 5),
          periodMonth: DateTime(2026, 11, 1),
          status: PaymentStatus.pendingVerification,
        );
        final store = MockGroupStore(
          groups: {
            'g1': MockGroupData(
              id: 'g1',
              name: 'Group',
              dueDay: 5,
              expectedPaisa: 70000,
              createdAt: DateTime(2026, 1, 1),
              roster: [
                MockRosterMember(
                  id: 'm1',
                  userId: 'u-demo',
                  name: 'Aarav',
                  roles: const {GroupRole.treasurer, GroupRole.member},
                  joinedAt: DateTime(2026, 1, 1),
                  expectedPaisa: 70000,
                ),
                MockRosterMember(
                  id: 'm2',
                  userId: 'u-priya',
                  name: 'Priya',
                  roles: const {GroupRole.treasurer, GroupRole.member},
                  joinedAt: DateTime(2026, 1, 1),
                  expectedPaisa: 70000,
                ),
              ],
              entries: [aaravPending],
            ),
          },
        );

        // Aarav (m1) checks updates: own payment is pending, but since Priya exists, Aarav cannot review own payment!
        final aaravRepo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-demo'),
        );
        final aaravItems = await aaravRepo.getUpdates(groupId: 'g1');
        expect(
          aaravItems.any((e) => e.id == 'treasurer-pending-payments'),
          isFalse,
        );

        // Priya (m2) checks updates: can review Aarav's payment!
        final priyaRepo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-priya'),
        );
        final priyaItems = await priyaRepo.getUpdates(groupId: 'g1');
        expect(
          priyaItems.any((e) => e.id == 'treasurer-pending-payments'),
          isTrue,
        );
      },
    );

    test('treasurer sees approved requests awaiting execution', () async {
      final approvedReq = MockApprovalRequest(
        id: 'apr-wait',
        groupId: 'g1',
        kind: ActivityKind.expense,
        requesterMemberId: 'm4',
        title: 'Tent Repair',
        payee: 'Repair Shop',
        description: null,
        amountPaisa: 30000,
        createdAt: DateTime(2026, 11, 1),
        eligibleMemberIds: {'m1', 'm2'},
        status: MockApprovalStatus.approved,
        closedAt: DateTime(2026, 11, 2),
        executedEntryId: null,
      );
      final store = createTestStore(approvals: [approvedReq]);

      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => makeUser('u-demo'), // treasurer
      );
      final items = await repo.getUpdates(groupId: 'g1');
      final execItem = items.firstWhere(
        (e) => e.id == 'appr-apr-wait-awaiting-execution',
      );

      expect(execItem.title, equals('Request awaiting execution: Tent Repair'));
      expect(execItem.body, contains('is approved and ready to be recorded'));
      expect(
        execItem.target,
        equals(const UpdateTarget.approvalDetail('apr-wait')),
      );
    });
  });

  group(
    'MockUpdatesRepository - Deterministic IDs, sorting, feed cap, and overrides',
    () {
      test('deterministic IDs are stable across multiple calls', () async {
        final store = createTestStore();
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-demo'),
        );

        final firstCall = await repo.getUpdates(groupId: 'g1');
        final secondCall = await repo.getUpdates(groupId: 'g1');

        expect(
          firstCall.map((e) => e.id).toList(),
          equals(secondCall.map((e) => e.id).toList()),
        );
      });

      test('items are sorted newest first by createdAt', () async {
        final store = createTestStore();
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-demo'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        for (int i = 0; i < items.length - 1; i++) {
          expect(
            items[i].createdAt.isAfter(items[i + 1].createdAt) ||
                items[i].createdAt.isAtSameMomentAs(items[i + 1].createdAt),
            isTrue,
            reason:
                'Item $i (${items[i].id}) should be >= item ${i + 1} (${items[i + 1].id})',
          );
        }
      });

      test('feed is capped at AppConstants.maxUpdatesFeedCount', () async {
        final manyReconciliations = List.generate(
          60,
          (i) => MockReconciliation(
            id: 'rec-$i',
            groupId: 'g1',
            statementDate: DateTime(2026, 1, 1).add(Duration(days: i)),
            bankBalancePaisa: 100000,
            recordedBalancePaisa: 100000,
            differencePaisa: 0,
            note: null,
            recordedByUserId: 'u-demo',
            recordedAt: DateTime(2026, 1, 1).add(Duration(days: i)),
          ),
        );
        final store = createTestStore(reconciliations: manyReconciliations);
        final repo = MockUpdatesRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => makeUser('u-sita'),
        );
        final items = await repo.getUpdates(groupId: 'g1');

        expect(items.length, equals(AppConstants.maxUpdatesFeedCount));
      });

      test(
        'custom updates injected override store and are sorted newest first',
        () async {
          final custom = [
            UpdateItem(
              id: 'old',
              kind: UpdateKind.reminder,
              title: 'Old',
              body: 'Old body',
              createdAt: DateTime(2026, 1, 1),
              isRead: false,
            ),
            UpdateItem(
              id: 'new',
              kind: UpdateKind.announcement,
              title: 'New',
              body: 'New body',
              createdAt: DateTime(2026, 6, 1),
              isRead: true,
            ),
          ];
          final repo = MockUpdatesRepository(
            latency: Duration.zero,
            updates: custom,
            currentUser: () => makeUser('u-demo'),
          );
          final items = await repo.getUpdates(groupId: 'g1');

          expect(items.first.id, equals('new'));
          expect(items.last.id, equals('old'));
        },
      );
    },
  );
}
