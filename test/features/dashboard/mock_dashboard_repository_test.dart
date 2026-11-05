import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  group('MockDashboardRepository', () {
    late MockDashboardRepository repository;

    setUp(() {
      repository = const MockDashboardRepository(latency: Duration.zero);
    });

    test(
      'derives financial summary accurately without pending contributions',
      () async {
        final summary = await repository.getDashboardSummary();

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
      },
    );

    test(
      'constructing summary with all members pending yields verifiedThisPeriod as zero',
      () async {
        final allPendingMembers = [
          const MemberPaymentStatus(
            memberId: 'm1',
            displayName: 'Nirvan (you)',
            expectedAmount: Money.paisa(70000),
            status: PaymentStatus.pendingVerification,
          ),
          const MemberPaymentStatus(
            memberId: 'm2',
            displayName: 'Sita',
            expectedAmount: Money.paisa(70000),
            status: PaymentStatus.pendingVerification,
          ),
          const MemberPaymentStatus(
            memberId: 'm3',
            displayName: 'Ram',
            expectedAmount: Money.paisa(70000),
            status: PaymentStatus.pendingVerification,
          ),
          const MemberPaymentStatus(
            memberId: 'm4',
            displayName: 'Hari',
            expectedAmount: Money.paisa(70000),
            status: PaymentStatus.pendingVerification,
          ),
        ];

        final allPendingRepo = MockDashboardRepository(
          latency: Duration.zero,
          members: allPendingMembers,
        );

        final summary = await allPendingRepo.getDashboardSummary();

        expect(summary.verifiedThisPeriod, equals(const Money.zero()));
        expect(summary.verifiedThisPeriod.paisa, equals(0));
        expect(summary.verifiedMemberCount, equals(0));
        expect(summary.pendingAmount, equals(Money.rupees(2800)));
        expect(summary.remainingToTarget, equals(Money.rupees(2800)));
      },
    );
  });
}
