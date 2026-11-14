import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/mock_group_helpers.dart';

void main() {
  group('MockDashboardRepository', () {
    late MockDashboardRepository repository;

    setUp(() {
      repository = MockDashboardRepository(latency: Duration.zero);
    });

    test('throws GroupAccessException for unknown groupId', () async {
      expect(
        () => repository.getDashboardSummary(groupId: 'unknown-group'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('derives financial summary accurately without pending contributions', () async {
      final summary = await repository.getDashboardSummary(groupId: 'g1');

      // 1. Group identity and period dates
      expect(summary.groupName, equals('Himalayan Crew'));
      expect(summary.periodStart, equals(DateTime(2026, 11, 1)));
      expect(summary.dueDate, equals(DateTime(2026, 11, 5)));

      // 2. Verified balance derived from 5,600 (historic) + 100 (interest) - 500 (expense) + 2,100 (this period)
      expect(summary.verifiedBalance, equals(Money.rupees(7300)));
      expect(summary.verifiedBalance.formatted, equals('NPR 7,300'));

      // 3. Pending amount is strictly excluded from verified balance
      expect(summary.pendingAmount, equals(Money.rupees(700)));
      expect(summary.pendingAmount.formatted, equals('NPR 700'));

      // 4. Verified this period
      expect(summary.verifiedThisPeriod, equals(Money.rupees(2100)));
      expect(summary.verifiedThisPeriod.formatted, equals('NPR 2,100'));

      // 5. Monthly target
      expect(summary.monthlyTarget, equals(Money.rupees(2800)));
      expect(summary.monthlyTarget.formatted, equals('NPR 2,800'));

      // 6. Remaining to target
      expect(summary.remainingToTarget, equals(Money.rupees(700)));
      expect(summary.remainingToTarget.formatted, equals('NPR 700'));

      // 7. Member counts
      expect(summary.verifiedMemberCount, equals(3));
      expect(summary.totalMemberCount, equals(4));

      // 8. Pending isolation check:
      // Verify that verified balance is strictly 7,300 and does NOT include pending 700.
      final verifiedFromMembersOnly = summary.members
          .where((m) => m.status == PaymentStatus.verified)
          .fold<int>(0, (acc, m) => acc + m.expectedAmount.paisa);
      expect(verifiedFromMembersOnly, equals(210000));

      expect(summary.verifiedBalance, equals(Money.rupees(7300)));
      expect(
        summary.verifiedBalance + summary.pendingAmount,
        equals(Money.rupees(8000)),
      );
      expect(
        summary.verifiedBalance,
        isNot(equals(summary.verifiedBalance + summary.pendingAmount)),
      );

      // 9. Recent activity: 5 newest entries, descending order, pending included
      expect(summary.recentActivity.length, equals(5));
      expect(summary.recentActivity[0].title, equals("Hari's contribution"));
      expect(
        summary.recentActivity[0].occurredAt,
        equals(DateTime(2026, 11, 4)),
      );
      expect(
        summary.recentActivity[0].status,
        equals(PaymentStatus.pendingVerification),
      );
      expect(summary.recentActivity[0].amount, equals(Money.rupees(700)));
      expect(summary.recentActivity[0].signedAmount, equals(Money.rupees(700)));

      expect(summary.recentActivity[1].title, equals("Ram's contribution"));
      expect(
        summary.recentActivity[1].occurredAt,
        equals(DateTime(2026, 11, 3)),
      );
      expect(summary.recentActivity[1].status, equals(PaymentStatus.verified));

      expect(summary.recentActivity[2].title, equals("Sita's contribution"));
      expect(
        summary.recentActivity[2].occurredAt,
        equals(DateTime(2026, 11, 2)),
      );
      expect(summary.recentActivity[2].status, equals(PaymentStatus.verified));

      expect(summary.recentActivity[3].title, equals("Nirvan's contribution"));
      expect(
        summary.recentActivity[3].occurredAt,
        equals(DateTime(2026, 11, 1)),
      );
      expect(summary.recentActivity[3].status, equals(PaymentStatus.verified));

      expect(summary.recentActivity[4].title, equals('Group dinner'));
      expect(
        summary.recentActivity[4].occurredAt,
        equals(DateTime(2026, 10, 30)),
      );
      expect(summary.recentActivity[4].status, equals(PaymentStatus.verified));
      expect(summary.recentActivity[4].amount, equals(Money.rupees(500)));
      expect(
        summary.recentActivity[4].signedAmount,
        equals(Money.rupees(-500)),
      );

      // Verify the first pending item is strictly excluded from verifiedBalance
      expect(
        summary.verifiedBalance,
        isNot(
          equals(summary.verifiedBalance + summary.recentActivity.first.amount),
        ),
      );

      // 10. Upcoming deadlines: 2 items, dates and outstanding counts
      expect(summary.upcomingDeadlines.length, equals(2));
      expect(
        summary.upcomingDeadlines[0].title,
        equals('November contributions'),
      );
      expect(
        summary.upcomingDeadlines[0].dueDate,
        equals(DateTime(2026, 11, 5)),
      );
      expect(summary.upcomingDeadlines[0].outstandingMemberCount, equals(1));

      expect(
        summary.upcomingDeadlines[1].title,
        equals('December contributions'),
      );
      expect(
        summary.upcomingDeadlines[1].dueDate,
        equals(DateTime(2026, 12, 5)),
      );
      expect(summary.upcomingDeadlines[1].outstandingMemberCount, equals(4));

      // 11. balanceHistory: 3 points (Sep, Oct, Nov)
      expect(summary.balanceHistory.length, equals(3));

      final sepPoint = summary.balanceHistory[0];
      expect(sepPoint.month, equals(DateTime(2026, 9)));
      expect(sepPoint.verifiedBalanceAtMonthEnd, equals(Money.rupees(2800)));
      expect(sepPoint.isCurrentMonth, isFalse);

      final octPoint = summary.balanceHistory[1];
      expect(octPoint.month, equals(DateTime(2026, 10)));
      expect(octPoint.verifiedBalanceAtMonthEnd, equals(Money.rupees(5200)));
      expect(octPoint.isCurrentMonth, isFalse);

      final novPoint = summary.balanceHistory[2];
      expect(novPoint.month, equals(DateTime(2026, 11)));
      expect(novPoint.verifiedBalanceAtMonthEnd, equals(Money.rupees(7300)));
      expect(novPoint.isCurrentMonth, isTrue);

      // Nov history point strictly agrees with verifiedBalance (chart & balance card consistency)
      expect(
        novPoint.verifiedBalanceAtMonthEnd,
        equals(summary.verifiedBalance),
      );

      // Pending never contributes to history points
      final balancePlusPending =
          novPoint.verifiedBalanceAtMonthEnd + summary.pendingAmount;
      for (final p in summary.balanceHistory) {
        expect(p.verifiedBalanceAtMonthEnd, isNot(equals(balancePlusPending)));
      }
    });

    test(
      'catch-up contribution follows its period for obligations but occurrence for balance history',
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
        final summary = await MockDashboardRepository(
          latency: Duration.zero,
          groups: groupsWith(entries: entries),
        ).getDashboardSummary(groupId: 'g1');

        expect(summary.verifiedThisPeriod, Money.rupees(2100));
        expect(summary.verifiedBalance, Money.rupees(8000));
        expect(
          summary.balanceHistory[1].verifiedBalanceAtMonthEnd,
          Money.rupees(5200),
        );
        expect(
          summary.balanceHistory[2].verifiedBalanceAtMonthEnd,
          Money.rupees(8000),
        );
      },
    );

    group('Injected entries scenarios (real single derivation path)', () {
      test(
        '(i) all Nov contributions pending -> verifiedThisPeriod zero, all members pending, balance equals Oct month-end',
        () async {
          final entries = [
            // Sep
            MockLedgerEntry(
              id: 's1',
              kind: ActivityKind.contribution,
              title: "Nirvan's contribution",
              occurredAt: DateTime(2026, 9, 1),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm1',
            ),
            MockLedgerEntry(
              id: 's2',
              kind: ActivityKind.contribution,
              title: "Sita's contribution",
              occurredAt: DateTime(2026, 9, 2),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm2',
            ),
            MockLedgerEntry(
              id: 's3',
              kind: ActivityKind.contribution,
              title: "Ram's contribution",
              occurredAt: DateTime(2026, 9, 3),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm3',
            ),
            MockLedgerEntry(
              id: 's4',
              kind: ActivityKind.contribution,
              title: "Hari's contribution",
              occurredAt: DateTime(2026, 9, 4),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm4',
            ),
            // Oct
            MockLedgerEntry(
              id: 'o1',
              kind: ActivityKind.contribution,
              title: "Nirvan's contribution",
              occurredAt: DateTime(2026, 10, 1),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm1',
            ),
            MockLedgerEntry(
              id: 'o2',
              kind: ActivityKind.contribution,
              title: "Sita's contribution",
              occurredAt: DateTime(2026, 10, 2),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm2',
            ),
            MockLedgerEntry(
              id: 'o3',
              kind: ActivityKind.contribution,
              title: "Ram's contribution",
              occurredAt: DateTime(2026, 10, 3),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm3',
            ),
            MockLedgerEntry(
              id: 'o4',
              kind: ActivityKind.contribution,
              title: "Hari's contribution",
              occurredAt: DateTime(2026, 10, 4),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm4',
            ),
            MockLedgerEntry(
              id: 'o5',
              kind: ActivityKind.interest,
              title: 'Bank interest',
              occurredAt: DateTime(2026, 10, 28),
              magnitudePaisa: 10000,
              status: PaymentStatus.verified,
            ),
            MockLedgerEntry(
              id: 'o6',
              kind: ActivityKind.expense,
              title: 'Group dinner',
              occurredAt: DateTime(2026, 10, 30),
              magnitudePaisa: 50000,
              status: PaymentStatus.verified,
            ),
            // Nov: all 4 pending
            MockLedgerEntry(
              id: 'n1',
              kind: ActivityKind.contribution,
              title: "Nirvan's contribution",
              occurredAt: DateTime(2026, 11, 1),
              magnitudePaisa: 70000,
              status: PaymentStatus.pendingVerification,
              memberId: 'm1',
            ),
            MockLedgerEntry(
              id: 'n2',
              kind: ActivityKind.contribution,
              title: "Sita's contribution",
              occurredAt: DateTime(2026, 11, 2),
              magnitudePaisa: 70000,
              status: PaymentStatus.pendingVerification,
              memberId: 'm2',
            ),
            MockLedgerEntry(
              id: 'n3',
              kind: ActivityKind.contribution,
              title: "Ram's contribution",
              occurredAt: DateTime(2026, 11, 3),
              magnitudePaisa: 70000,
              status: PaymentStatus.pendingVerification,
              memberId: 'm3',
            ),
            MockLedgerEntry(
              id: 'n4',
              kind: ActivityKind.contribution,
              title: "Hari's contribution",
              occurredAt: DateTime(2026, 11, 4),
              magnitudePaisa: 70000,
              status: PaymentStatus.pendingVerification,
              memberId: 'm4',
            ),
          ];

          final repo = MockDashboardRepository(
            latency: Duration.zero,
            groups: groupsWith(entries: entries),
          );
          final summary = await repo.getDashboardSummary(groupId: 'g1');

          expect(summary.verifiedThisPeriod, equals(const Money.zero()));
          expect(summary.verifiedMemberCount, equals(0));
          for (final m in summary.members) {
            expect(m.status, equals(PaymentStatus.pendingVerification));
          }
          expect(summary.verifiedBalance, equals(Money.rupees(5200)));
          expect(
            summary.balanceHistory.last.verifiedBalanceAtMonthEnd,
            equals(Money.rupees(5200)),
          );
          expect(summary.pendingAmount, equals(Money.rupees(2800)));
        },
      );

      test(
        '(ii) an extra verified withdrawal entry reduces the balance and the history',
        () async {
          final entriesWithWithdrawal = [
            MockLedgerEntry(
              id: 'e1',
              kind: ActivityKind.contribution,
              title: "Nirvan's contribution",
              occurredAt: DateTime(2026, 10, 1),
              magnitudePaisa: 70000,
              status: PaymentStatus.verified,
              memberId: 'm1',
            ),
            MockLedgerEntry(
              id: 'e2',
              kind: ActivityKind.withdrawal,
              title: 'Emergency withdrawal',
              occurredAt: DateTime(2026, 10, 15),
              magnitudePaisa: 20000,
              status: PaymentStatus.verified,
            ),
          ];

          final repo = MockDashboardRepository(
            latency: Duration.zero,
            groups: groupsWith(entries: entriesWithWithdrawal),
          );
          final summary = await repo.getDashboardSummary(groupId: 'g1');

          // 700 - 200 = 500
          expect(summary.verifiedBalance, equals(Money.rupees(500)));
          expect(
            summary.balanceHistory.first.verifiedBalanceAtMonthEnd,
            equals(Money.rupees(500)),
          );
        },
      );

      test('(iii) a member with no Nov entry -> notSubmitted', () async {
        final entriesWithoutHari = [
          MockLedgerEntry(
            id: 'e1',
            kind: ActivityKind.contribution,
            title: "Nirvan's contribution",
            occurredAt: DateTime(2026, 11, 1),
            magnitudePaisa: 70000,
            status: PaymentStatus.verified,
            memberId: 'm1',
          ),
        ];

        final repo = MockDashboardRepository(
          latency: Duration.zero,
          groups: groupsWith(entries: entriesWithoutHari),
        );
        final summary = await repo.getDashboardSummary(groupId: 'g1');

        final nirvan = summary.members.firstWhere((m) => m.memberId == 'm1');
        expect(nirvan.status, equals(PaymentStatus.verified));

        final hari = summary.members.firstWhere((m) => m.memberId == 'm4');
        expect(hari.status, equals(PaymentStatus.notSubmitted));
      });

      test(
        '(iv) empty entries -> zero balance, empty history, no crash',
        () async {
          final repo = MockDashboardRepository(
            latency: Duration.zero,
            groups: groupsWith(entries: []),
          );
          final summary = await repo.getDashboardSummary(groupId: 'g1');

          expect(summary.verifiedBalance, equals(const Money.zero()));
          expect(summary.pendingAmount, equals(const Money.zero()));
          expect(summary.verifiedThisPeriod, equals(const Money.zero()));
          expect(summary.balanceHistory, isEmpty);
          expect(summary.recentActivity, isEmpty);
          for (final m in summary.members) {
            expect(m.status, equals(PaymentStatus.notSubmitted));
          }
        },
      );
    });
  });
}
