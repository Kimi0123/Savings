import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  group('MockTransactionsRepository', () {
    test(
      'default data yields 14 records newest first with correct member details and signs',
      () async {
        const repo = MockTransactionsRepository(latency: Duration.zero);
        final transactions = await repo.getTransactions();

        expect(transactions.length, equals(14));

        // First record is Hari's November 4 pending contribution
        final first = transactions.first;
        expect(first.id, equals('e14'));
        expect(first.title, equals("Hari's contribution"));
        expect(first.occurredAt, equals(DateTime(2026, 11, 4)));
        expect(first.kind, equals(ActivityKind.contribution));
        expect(first.status, equals(PaymentStatus.pendingVerification));
        expect(first.paymentMethod, equals(PaymentMethod.cash));
        expect(first.memberName, equals('Hari'));
        expect(first.memberId, equals('m4'));
        expect(first.amount, equals(Money.rupees(700)));
        expect(first.signedAmount, equals(Money.rupees(700)));
        expect(first.countsTowardVerifiedBalance, isFalse);

        // Expense has negative signedAmount and cash method
        final expense = transactions.firstWhere((t) => t.id == 'e10');
        expect(expense.kind, equals(ActivityKind.expense));
        expect(expense.amount, equals(Money.rupees(500)));
        expect(expense.signedAmount, equals(Money.rupees(-500)));
        expect(expense.countsTowardVerifiedBalance, isTrue);
        expect(expense.paymentMethod, equals(PaymentMethod.cash));
        expect(expense.note, equals('Monthly group dinner'));

        // Interest has no payment method and correct note
        final interest = transactions.firstWhere((t) => t.id == 'e09');
        expect(interest.kind, equals(ActivityKind.interest));
        expect(interest.amount, equals(Money.rupees(100)));
        expect(interest.signedAmount, equals(Money.rupees(100)));
        expect(interest.countsTowardVerifiedBalance, isTrue);
        expect(interest.paymentMethod, isNull);
        expect(interest.note, equals('Savings account interest'));
      },
    );

    test('getTransaction returns found record or null when unknown', () async {
      const repo = MockTransactionsRepository(latency: Duration.zero);

      final found = await repo.getTransaction('e01');
      expect(found, isNotNull);
      expect(found!.id, equals('e01'));
      expect(found.title, equals("Nirvan's contribution"));
      expect(found.memberName, equals('Nirvan'));
      expect(found.paymentMethod, equals(PaymentMethod.esewa));

      final notFound = await repo.getTransaction('unknown_id');
      expect(notFound, isNull);
    });

    test('injected entries work through the real repository path', () async {
      final customEntries = [
        MockLedgerEntry(
          id: 'custom_1',
          kind: ActivityKind.contribution,
          title: 'Custom Inflow',
          occurredAt: DateTime(2026, 11, 5),
          magnitudePaisa: 50000,
          status: PaymentStatus.rejected,
          memberId: 'm1',
        ),
      ];

      final repo = MockTransactionsRepository(
        latency: Duration.zero,
        entries: customEntries,
      );

      final list = await repo.getTransactions();
      expect(list.length, equals(1));
      expect(list.first.id, equals('custom_1'));
      expect(list.first.countsTowardVerifiedBalance, isFalse);
      expect(list.first.memberName, equals('Nirvan'));

      const emptyRepo = MockTransactionsRepository(
        latency: Duration.zero,
        entries: [],
      );
      final emptyList = await emptyRepo.getTransactions();
      expect(emptyList, isEmpty);
    });

    test(
      'RECONCILIATION: transactions verified sum equals dashboard verifiedBalance and pending matches',
      () async {
        const txRepo = MockTransactionsRepository(latency: Duration.zero);
        const dashRepo = MockDashboardRepository(latency: Duration.zero);

        final transactions = await txRepo.getTransactions();
        final summary = await dashRepo.getDashboardSummary();

        // 1. Sum of signed amounts for records where countsTowardVerifiedBalance is true
        var verifiedPaisaSum = 0;
        for (final tx in transactions) {
          if (tx.countsTowardVerifiedBalance) {
            verifiedPaisaSum += tx.signedAmount.paisa;
          }
        }
        final verifiedSum = Money.paisa(verifiedPaisaSum);

        expect(verifiedSum, equals(summary.verifiedBalance));
        expect(verifiedSum.formatted, equals('NPR 7,300'));

        // 2. Sum of pending inflows equals pendingAmount
        var pendingPaisaSum = 0;
        for (final tx in transactions) {
          if (tx.status == PaymentStatus.pendingVerification &&
              !tx.kind.isOutflow) {
            pendingPaisaSum += tx.amount.paisa;
          }
        }
        final pendingSum = Money.paisa(pendingPaisaSum);

        expect(pendingSum, equals(summary.pendingAmount));
        expect(pendingSum.formatted, equals('NPR 700'));
      },
    );
  });
}
