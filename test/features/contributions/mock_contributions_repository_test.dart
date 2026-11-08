import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/domain/entities/contribution_obligation.dart';
import 'package:broke_travelers/features/contributions/domain/entities/contribution_period.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

MockGroupData _copyGroup(
  MockGroupData source, {
  String? id,
  String? name,
  int? expectedPaisa,
  int? dueDay,
  DateTime? createdAt,
  List<MockRosterMember>? roster,
  List<MockLedgerEntry>? entries,
}) => MockGroupData(
  id: id ?? source.id,
  name: name ?? source.name,
  expectedPaisa: expectedPaisa ?? source.expectedPaisa,
  dueDay: dueDay ?? source.dueDay,
  createdAt: createdAt ?? source.createdAt,
  roster: roster ?? source.roster,
  entries: entries ?? source.entries,
);

Map<String, MockGroupData> _groupsWith(MockGroupData group) => {
  ...kMockGroups,
  group.id: group,
};

MockGroupData _newGroup({
  String id = 'g2',
  int expectedPaisa = 125000,
  DateTime? createdAt,
  List<MockRosterMember>? roster,
  List<MockLedgerEntry> entries = const [],
}) => MockGroupData(
  id: id,
  name: 'Separate Group',
  expectedPaisa: expectedPaisa,
  dueDay: 15,
  createdAt: createdAt ?? DateTime(2026, 11, 1),
  roster:
      roster ??
      [
        MockRosterMember(
          id: '$id-owner',
          name: 'Other Owner',
          roles: const {GroupRole.owner, GroupRole.treasurer},
          joinedAt: createdAt ?? DateTime(2026, 11, 1),
          expectedPaisa: expectedPaisa,
          userId: 'u-other',
        ),
      ],
  entries: entries,
);

ContributionObligation _obligation(
  ContributionPeriodDetail detail,
  String memberId,
) => detail.obligations.singleWhere((item) => item.memberId == memberId);

Future<ContributionPeriodDetail> _period(
  MockContributionsRepository repository,
  String periodId, {
  String groupId = 'g1',
}) async {
  final detail = await repository.getPeriod(
    groupId: groupId,
    periodId: periodId,
  );
  expect(detail, isNotNull);
  return detail!;
}

void main() {
  group('MockContributionsRepository', () {
    late MockContributionsRepository repository;

    setUp(() {
      repository = MockContributionsRepository(latency: Duration.zero);
    });

    test(
      'returns seeded periods newest first and marks only the anchor current',
      () async {
        final periods = await repository.getPeriods(groupId: 'g1');

        expect(periods.map((period) => period.id), [
          '2026-11',
          '2026-10',
          '2026-09',
        ]);
        expect(periods.map((period) => period.isCurrent), [true, false, false]);
        expect(periods.map((period) => period.month), [
          DateTime(2026, 11, 1),
          DateTime(2026, 10, 1),
          DateTime(2026, 9, 1),
        ]);
      },
    );

    test(
      'assigns catch-up contributions to their explicit period, not occurrence month',
      () async {
        final group = kMockGroups['g1']!;
        final entries = [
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
        ];
        final repo = MockContributionsRepository(
          latency: Duration.zero,
          groups: _groupsWith(_copyGroup(group, entries: entries)),
        );

        final october = await _period(repo, '2026-10');
        final november = await _period(repo, '2026-11');
        expect(october.summary.verifiedReceived, Money.rupees(3500));
        expect(_obligation(october, 'm1').status, PaymentStatus.verified);
        expect(november.summary.verifiedReceived, Money.rupees(2100));
        expect(_obligation(november, 'm1').status, PaymentStatus.verified);
      },
    );

    test(
      'September and October obligations reconcile to four verified payments',
      () async {
        for (final periodId in ['2026-09', '2026-10']) {
          final detail = await _period(repository, periodId);
          final summary = detail.summary;
          expect(detail.obligations, hasLength(4));
          expect(
            detail.obligations.every(
              (obligation) =>
                  obligation.status == PaymentStatus.verified &&
                  obligation.paid == Money.rupees(700),
            ),
            isTrue,
          );
          expect(summary.expectedTotal, Money.rupees(2800));
          expect(summary.verifiedReceived, Money.rupees(2800));
          expect(summary.pendingTotal, const Money.zero());
          expect(summary.aggregateStatus, PaymentStatus.verified);
        }
      },
    );

    test(
      'November separates verified and pending obligations and viewer',
      () async {
        final detail = await _period(repository, '2026-11');
        final summary = detail.summary;

        for (final memberId in ['m1', 'm2', 'm3']) {
          expect(_obligation(detail, memberId).status, PaymentStatus.verified);
          expect(_obligation(detail, memberId).paid, Money.rupees(700));
        }
        final hari = _obligation(detail, 'm4');
        expect(hari.status, PaymentStatus.pendingVerification);
        expect(hari.paid, Money.rupees(700));
        expect(hari.recordedAt, DateTime(2026, 11, 4));
        expect(summary.expectedTotal, Money.rupees(2800));
        expect(summary.verifiedReceived, Money.rupees(2100));
        expect(summary.pendingTotal, Money.rupees(700));
        expect(summary.verifiedObligationCount, 3);
        expect(summary.aggregateStatus, PaymentStatus.pendingVerification);
        expect(
          detail.obligations
              .where((obligation) => obligation.isCurrentUser)
              .map((obligation) => obligation.memberId),
          ['m1'],
        );
      },
    );

    test('period ledger totals reconcile with the dashboard summary', () async {
      final periods = await repository.getPeriods(groupId: 'g1');
      final verifiedContributions = periods.fold(
        const Money.zero(),
        (total, period) => total + period.verifiedReceived,
      );
      final interest = Money.rupees(100);
      final expense = Money.rupees(500);
      final dashboard = await MockDashboardRepository(
        latency: Duration.zero,
        groups: repository.groups,
      ).getDashboardSummary(groupId: 'g1');
      final current = await _period(repository, '2026-11');

      expect(verifiedContributions, Money.rupees(7700));
      expect(verifiedContributions + interest - expense, Money.rupees(7300));
      expect(
        verifiedContributions + interest - expense,
        dashboard.verifiedBalance,
      );
      expect(current.summary.expectedTotal, dashboard.monthlyTarget);
      expect(current.summary.obligatedCount, dashboard.totalMemberCount);
      expect(
        current.summary.verifiedObligationCount,
        dashboard.verifiedMemberCount,
      );
      expect(current.summary.pendingTotal, dashboard.pendingAmount);
    });

    test(
      'members joining mid-history owe only from their join month',
      () async {
        final group = kMockGroups['g1']!;
        final newMember = MockRosterMember(
          id: 'm5',
          name: 'New Member',
          roles: const {GroupRole.member},
          joinedAt: DateTime(2026, 11, 10),
          expectedPaisa: group.expectedPaisa,
          userId: 'u-new',
        );
        final groups = _groupsWith(
          _copyGroup(group, roster: [...group.roster, newMember]),
        );
        final repo = MockContributionsRepository(
          latency: Duration.zero,
          groups: groups,
          currentUserId: () => 'u-new',
        );
        final september = await _period(repo, '2026-09');
        final october = await _period(repo, '2026-10');
        final november = await _period(repo, '2026-11');

        expect(
          september.obligations.any((item) => item.memberId == 'm5'),
          isFalse,
        );
        expect(
          october.obligations.any((item) => item.memberId == 'm5'),
          isFalse,
        );
        final novemberObligation = _obligation(november, 'm5');
        expect(novemberObligation.status, PaymentStatus.notSubmitted);
        expect(novemberObligation.paid, const Money.zero());
        expect(novemberObligation.isCurrentUser, isTrue);
      },
    );

    test(
      'a member who left in November is excluded only from that period',
      () async {
        final group = kMockGroups['g1']!;
        final roster = group.roster
            .map(
              (member) => member.id == 'm2'
                  ? member.copyWith(leftAt: DateTime(2026, 11, 15))
                  : member,
            )
            .toList();
        final repo = MockContributionsRepository(
          latency: Duration.zero,
          groups: _groupsWith(_copyGroup(group, roster: roster)),
        );
        final september = await _period(repo, '2026-09');
        final october = await _period(repo, '2026-10');
        final november = await _period(repo, '2026-11');

        expect(_obligation(september, 'm2').status, PaymentStatus.verified);
        expect(_obligation(october, 'm2').status, PaymentStatus.verified);
        expect(november.obligations, hasLength(3));
        expect(
          november.obligations.any((item) => item.memberId == 'm2'),
          isFalse,
        );
        expect(november.summary.expectedTotal, Money.rupees(2100));
        expect(november.summary.verifiedReceived, Money.rupees(2100));
      },
    );

    test(
      'derives overdue and rejected obligations with aggregate precedence',
      () async {
        final group = kMockGroups['g1']!;
        final entries =
            group.entries
                .where((entry) => entry.id != 'e02' && entry.id != 'e04')
                .toList()
              ..add(
                MockLedgerEntry(
                  id: 'rejected-september',
                  kind: ActivityKind.contribution,
                  title: 'Rejected September contribution',
                  occurredAt: DateTime(2026, 9, 20),
                  magnitudePaisa: 70000,
                  status: PaymentStatus.rejected,
                  memberId: 'm2',
                ),
              );
        final repo = MockContributionsRepository(
          latency: Duration.zero,
          groups: _groupsWith(_copyGroup(group, entries: entries)),
        );
        final september = await _period(repo, '2026-09');

        final sita = _obligation(september, 'm2');
        expect(sita.status, PaymentStatus.rejected);
        expect(sita.paid, const Money.zero());
        expect(sita.recordedAt, DateTime(2026, 9, 20));
        final hari = _obligation(september, 'm4');
        expect(hari.status, PaymentStatus.overdue);
        expect(hari.paid, const Money.zero());
        expect(hari.recordedAt, isNull);
        expect(september.summary.aggregateStatus, PaymentStatus.overdue);

        final rejectedOnlyEntries =
            group.entries.where((entry) => entry.id != 'e02').toList()..add(
              MockLedgerEntry(
                id: 'rejected-september-only',
                kind: ActivityKind.contribution,
                title: 'Rejected September contribution',
                occurredAt: DateTime(2026, 9, 20),
                magnitudePaisa: 70000,
                status: PaymentStatus.rejected,
                memberId: 'm2',
              ),
            );
        final rejectedOnlyRepository = MockContributionsRepository(
          latency: Duration.zero,
          groups: _groupsWith(_copyGroup(group, entries: rejectedOnlyEntries)),
        );
        final rejectedOnly = await _period(rejectedOnlyRepository, '2026-09');
        expect(rejectedOnly.summary.aggregateStatus, PaymentStatus.rejected);

        final pendingAndRejectedEntries = [
          ...group.entries,
          MockLedgerEntry(
            id: 'rejected-november',
            kind: ActivityKind.contribution,
            title: 'Rejected November contribution',
            occurredAt: DateTime(2026, 11, 5),
            magnitudePaisa: 70000,
            status: PaymentStatus.rejected,
            memberId: 'm2',
          ),
        ];
        final pendingAndRejectedRepository = MockContributionsRepository(
          latency: Duration.zero,
          groups: _groupsWith(
            _copyGroup(group, entries: pendingAndRejectedEntries),
          ),
        );
        final pendingAndRejected = await _period(
          pendingAndRejectedRepository,
          '2026-11',
        );
        expect(
          pendingAndRejected.summary.aggregateStatus,
          PaymentStatus.pendingVerification,
        );
      },
    );

    test('empty-ledger group has only its anchor obligation period', () async {
      final group = _newGroup(
        expectedPaisa: 70000,
        createdAt: DateTime(2026, 11, 1),
      );
      final repo = MockContributionsRepository(
        latency: Duration.zero,
        groups: _groupsWith(group),
      );
      final periods = await repo.getPeriods(groupId: 'g2');
      final detail = await _period(repo, '2026-11', groupId: 'g2');

      expect(periods, hasLength(1));
      expect(periods.single.id, '2026-11');
      expect(detail.obligations, hasLength(1));
      expect(detail.obligations.single.status, PaymentStatus.notSubmitted);
      expect(detail.summary.expectedTotal, Money.rupees(700));
      expect(detail.summary.verifiedReceived, const Money.zero());
    });

    test(
      'period with no obligated members aggregates to not submitted',
      () async {
        final group = _newGroup(id: 'g3', roster: []);
        final repo = MockContributionsRepository(
          latency: Duration.zero,
          groups: _groupsWith(group),
        );
        final detail = await _period(repo, '2026-11', groupId: 'g3');

        expect(detail.obligations, isEmpty);
        expect(detail.summary.obligatedCount, 0);
        expect(detail.summary.aggregateStatus, PaymentStatus.notSubmitted);
      },
    );

    test(
      'rejects unknown groups, isolates tenant data, and returns null for invalid periods',
      () async {
        final group2 = _newGroup(expectedPaisa: 123400);
        final groups = _groupsWith(group2);
        final repo = MockContributionsRepository(
          latency: Duration.zero,
          groups: groups,
        );

        await expectLater(
          repo.getPeriods(groupId: 'missing'),
          throwsA(isA<GroupAccessException>()),
        );
        await expectLater(
          repo.getPeriod(groupId: 'missing', periodId: 'bad'),
          throwsA(isA<GroupAccessException>()),
        );
        expect(
          await repo.getPeriod(groupId: 'g2', periodId: 'not-a-period'),
          isNull,
        );
        expect(
          await repo.getPeriod(groupId: 'g2', periodId: '2026-10'),
          isNull,
        );
        final detail = await _period(repo, '2026-11', groupId: 'g2');
        expect(detail.obligations.map((item) => item.memberId), ['g2-owner']);
        expect(detail.obligations.map((item) => item.memberName), [
          'Other Owner',
        ]);
        expect(detail.summary.expectedTotal, Money.rupees(1234));
        expect(detail.summary.verifiedReceived, const Money.zero());
      },
    );

    test(
      'money totals are Money values and pending entries stay outside verified',
      () async {
        final detail = await _period(repository, '2026-11');
        final summary = detail.summary;

        expect(summary.expectedTotal, isA<Money>());
        expect(summary.verifiedReceived, isA<Money>());
        expect(summary.pendingTotal, isA<Money>());
        for (final obligation in detail.obligations) {
          expect(obligation.expected, isA<Money>());
          expect(obligation.paid, isA<Money>());
        }
        expect(summary.verifiedReceived, Money.rupees(2100));
        expect(summary.pendingTotal, Money.rupees(700));
        expect(summary.verifiedReceived, isNot(Money.rupees(2800)));
      },
    );
  });
}
