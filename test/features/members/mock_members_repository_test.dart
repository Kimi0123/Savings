import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/mock_group_helpers.dart';

void main() {
  group('MockMembersRepository', () {
    late MockMembersRepository repository;

    setUp(() {
      repository = MockMembersRepository(latency: Duration.zero);
    });

    test('throws GroupAccessException for unknown groupId', () async {
      expect(
        () => repository.getMembers(groupId: 'unknown-group'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        () => repository.getMemberDetail(
          groupId: 'unknown-group',
          memberId: 'm1',
        ),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test(
      'getMembers returns roster in order with correct roles and current status',
      () async {
        final members = await repository.getMembers(groupId: 'g1');

        expect(members.length, equals(4));

        // 1. Roster order & names
        expect(members[0].id, equals('m1'));
        expect(members[0].displayName, equals('Nirvan'));
        expect(members[0].isCurrentUser, isTrue);
        expect(
          members[0].roles,
          equals({GroupRole.owner, GroupRole.treasurer}),
        );
        expect(members[0].currentPeriodStatus, equals(PaymentStatus.verified));

        expect(members[1].id, equals('m2'));
        expect(members[1].displayName, equals('Sita'));
        expect(members[1].isCurrentUser, isFalse);
        expect(members[1].roles, equals({GroupRole.member}));
        expect(members[1].currentPeriodStatus, equals(PaymentStatus.verified));

        expect(members[2].id, equals('m3'));
        expect(members[2].displayName, equals('Ram'));
        expect(members[2].isCurrentUser, isFalse);
        expect(members[2].roles, equals({GroupRole.member}));
        expect(members[2].currentPeriodStatus, equals(PaymentStatus.verified));

        expect(members[3].id, equals('m4'));
        expect(members[3].displayName, equals('Hari'));
        expect(members[3].isCurrentUser, isFalse);
        expect(members[3].roles, equals({GroupRole.member}));
        expect(
          members[3].currentPeriodStatus,
          equals(PaymentStatus.pendingVerification),
        );
      },
    );

    test(
      'member history assigns catch-up entry to its explicit contribution period',
      () async {
        final group = kMockGroups['g1']!;
        final groups = groupsWith(
          entries: [
            ...group.entries,
            MockLedgerEntry(
              id: 'october-catch-up',
              kind: ActivityKind.contribution,
              title: "Nirvan's October contribution",
              occurredAt: DateTime(2026, 11, 8),
              periodMonth: DateTime(2026, 10, 1),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm1',
            ),
          ],
        );
        final repository = MockMembersRepository(
          latency: Duration.zero,
          groups: groups,
        );

        final detail = await repository.getMemberDetail(
          groupId: 'g1',
          memberId: 'm1',
        );

        expect(detail, isNotNull);
        final october = detail!.history.singleWhere(
          (record) => record.month == DateTime(2026, 10),
        );
        final november = detail.history.singleWhere(
          (record) => record.month == DateTime(2026, 11),
        );
        expect(october.recordedAt, DateTime(2026, 11, 8));
        expect(october.paid, Money.rupees(700));
        expect(november.recordedAt, DateTime(2026, 11, 1));
        expect(november.paid, Money.rupees(700));
      },
    );

    test('derives the viewer marker from the session user id', () async {
      final roster = [
        ...kMockRoster.take(1),
        MockRosterMember(
          id: 'm2',
          name: 'Sita',
          roles: const {GroupRole.member},
          joinedAt: DateTime(2026, 9, 1),
          expectedPaisa: 700 * 100,
          userId: 'u-sita',
        ),
        ...kMockRoster.skip(2),
      ];
      final secondViewer = MockMembersRepository(
        latency: Duration.zero,
        groups: groupsWith(roster: roster),
        currentUserId: () => 'u-sita',
      );

      final members = await secondViewer.getMembers(groupId: 'g1');
      expect(members[0].isCurrentUser, isFalse);
      expect(members[1].isCurrentUser, isTrue);
    });

    test(
      'getMemberDetail for Nirvan produces verified NPR 2,100, pending 0, 3 verified months',
      () async {
        final detail = await repository.getMemberDetail(
          groupId: 'g1',
          memberId: 'm1',
        );

        expect(detail, isNotNull);
        expect(detail!.member.displayName, equals('Nirvan'));
        expect(detail.member.isCurrentUser, isTrue);
        expect(detail.verifiedTotal, equals(Money.rupees(2100)));
        expect(detail.pendingTotal, equals(const Money.zero()));
        expect(detail.verifiedMonthCount, equals(3));

        // History: Nov, Oct, Sep newest first
        expect(detail.history.length, equals(3));

        expect(detail.history[0].month, equals(DateTime(2026, 11, 1)));
        expect(detail.history[0].status, equals(PaymentStatus.verified));
        expect(detail.history[0].paid, equals(Money.rupees(700)));
        expect(detail.history[0].recordedAt, equals(DateTime(2026, 11, 1)));

        expect(detail.history[1].month, equals(DateTime(2026, 10, 1)));
        expect(detail.history[1].status, equals(PaymentStatus.verified));
        expect(detail.history[1].paid, equals(Money.rupees(700)));
        expect(detail.history[1].recordedAt, equals(DateTime(2026, 10, 1)));

        expect(detail.history[2].month, equals(DateTime(2026, 9, 1)));
        expect(detail.history[2].status, equals(PaymentStatus.verified));
        expect(detail.history[2].paid, equals(Money.rupees(700)));
        expect(detail.history[2].recordedAt, equals(DateTime(2026, 9, 1)));
      },
    );

    test(
      'getMemberDetail for Hari produces verified NPR 1,400, pending NPR 700, 2 verified months',
      () async {
        final detail = await repository.getMemberDetail(
          groupId: 'g1',
          memberId: 'm4',
        );

        expect(detail, isNotNull);
        expect(detail!.member.displayName, equals('Hari'));
        expect(detail.member.isCurrentUser, isFalse);
        expect(detail.verifiedTotal, equals(Money.rupees(1400)));
        expect(detail.pendingTotal, equals(Money.rupees(700)));
        expect(detail.verifiedMonthCount, equals(2));

        // History: Nov (pendingVerification), Oct (verified), Sep (verified)
        expect(detail.history.length, equals(3));

        expect(detail.history[0].month, equals(DateTime(2026, 11, 1)));
        expect(
          detail.history[0].status,
          equals(PaymentStatus.pendingVerification),
        );
        expect(detail.history[0].paid, equals(Money.rupees(700)));
        expect(detail.history[0].recordedAt, equals(DateTime(2026, 11, 4)));

        expect(detail.history[1].month, equals(DateTime(2026, 10, 1)));
        expect(detail.history[1].status, equals(PaymentStatus.verified));
        expect(detail.history[1].paid, equals(Money.rupees(700)));

        expect(detail.history[2].month, equals(DateTime(2026, 9, 1)));
        expect(detail.history[2].status, equals(PaymentStatus.verified));
        expect(detail.history[2].paid, equals(Money.rupees(700)));
      },
    );

    test('getMemberDetail returns null for unknown member id', () async {
      final detail = await repository.getMemberDetail(
        groupId: 'g1',
        memberId: 'unknown_id',
      );
      expect(detail, isNull);
    });

    test(
      'injected entries handles overdue past month and notSubmitted current month',
      () async {
        // Member m2 has a Sep entry, but no Oct entry and no Nov entry
        final customEntries = [
          MockLedgerEntry(
            id: 'custom_01',
            kind: ActivityKind.contribution,
            title: "Sita's contribution",
            occurredAt: DateTime(2026, 9, 5),
            magnitudePaisa: 70000,
            status: PaymentStatus.verified,
            memberId: 'm2',
          ),
        ];

        final customRepo = MockMembersRepository(
          latency: Duration.zero,
          groups: groupsWith(entries: customEntries),
        );

        final detail = await customRepo.getMemberDetail(
          groupId: 'g1',
          memberId: 'm2',
        );
        expect(detail, isNotNull);
        expect(detail!.verifiedTotal, equals(Money.rupees(700)));
        expect(detail.pendingTotal, equals(const Money.zero()));
        expect(detail.verifiedMonthCount, equals(1));

        expect(detail.history.length, equals(3));

        // Nov 2026 (current period) -> notSubmitted, paid zero
        expect(detail.history[0].month, equals(DateTime(2026, 11, 1)));
        expect(detail.history[0].status, equals(PaymentStatus.notSubmitted));
        expect(detail.history[0].paid, equals(const Money.zero()));
        expect(detail.history[0].recordedAt, isNull);

        // Oct 2026 (past period) -> overdue, paid zero
        expect(detail.history[1].month, equals(DateTime(2026, 10, 1)));
        expect(detail.history[1].status, equals(PaymentStatus.overdue));
        expect(detail.history[1].paid, equals(const Money.zero()));
        expect(detail.history[1].recordedAt, isNull);

        // Sep 2026 -> verified, paid NPR 700
        expect(detail.history[2].month, equals(DateTime(2026, 9, 1)));
        expect(detail.history[2].status, equals(PaymentStatus.verified));
        expect(detail.history[2].paid, equals(Money.rupees(700)));
      },
    );

    test('pending payments never increase verifiedTotal', () async {
      final pendingOnly = [
        MockLedgerEntry(
          id: 'p_01',
          kind: ActivityKind.contribution,
          title: "Nirvan's pending",
          occurredAt: DateTime(2026, 11, 2),
          magnitudePaisa: 150000,
          status: PaymentStatus.pendingVerification,
          memberId: 'm1',
        ),
      ];

      final repo = MockMembersRepository(
        latency: Duration.zero,
        groups: groupsWith(entries: pendingOnly),
      );

      final detail = await repo.getMemberDetail(groupId: 'g1', memberId: 'm1');
      expect(detail, isNotNull);
      expect(detail!.verifiedTotal, equals(const Money.zero()));
      expect(detail.pendingTotal, equals(Money.rupees(1500)));
      expect(detail.verifiedMonthCount, equals(0));
    });

    test(
      'RECONCILIATION TEST: members verifiedTotal + interest - expense == dashboard verifiedBalance',
      () async {
        final membersRepo = MockMembersRepository(latency: Duration.zero);
        final dashboardRepo = MockDashboardRepository(latency: Duration.zero);

        final members = await membersRepo.getMembers(groupId: 'g1');
        var membersVerifiedSum = const Money.zero();
        var membersPendingSum = const Money.zero();

        for (final m in members) {
          final detail = await membersRepo.getMemberDetail(
            groupId: 'g1',
            memberId: m.id,
          );
          expect(detail, isNotNull);
          membersVerifiedSum += detail!.verifiedTotal;
          membersPendingSum += detail.pendingTotal;
        }

        // Assert member contribution components
        // Nirvan: NPR 2,100 + Sita: NPR 2,100 + Ram: NPR 2,100 + Hari: NPR 1,400 = NPR 7,700
        expect(membersVerifiedSum, equals(Money.rupees(7700)));
        // Hari pending: NPR 700
        expect(membersPendingSum, equals(Money.rupees(700)));

        final summary = await dashboardRepo.getDashboardSummary(groupId: 'g1');

        const interest = Money.paisa(100 * 100);
        const expense = Money.paisa(500 * 100);

        final reconciledBalance = membersVerifiedSum + interest - expense;

        expect(reconciledBalance, equals(summary.verifiedBalance));
        expect(summary.verifiedBalance, equals(Money.rupees(7300)));

        // Assert pending sums reconcile
        expect(membersPendingSum, equals(summary.pendingAmount));
        expect(summary.pendingAmount, equals(Money.rupees(700)));
      },
    );
  });
}
