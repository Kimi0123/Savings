import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/mock_group_helpers.dart';

void main() {
  group('MockTransactionsRepository', () {
    test('rejects detached maps and shares a supplied store', () async {
      final groups = groupsWith(
        roster: [
          ...kMockRoster,
          MockRosterMember(
            id: 'm5',
            name: 'Member B',
            roles: {GroupRole.member},
            joinedAt: DateTime(2026, 9, 1),
            expectedPaisa: 70000,
            userId: 'u-b',
          ),
        ],
      );
      final store = MockGroupStore(groups: groups);
      expect(
        () =>
            MockTransactionsRepository(latency: Duration.zero, groups: groups),
        throwsArgumentError,
      );

      final transactions = MockTransactionsRepository(
        latency: Duration.zero,
        store: store,
        groups: store.groups,
      );
      final payments = MockPaymentsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => const AuthUser(
          id: 'u-b',
          name: 'Member B',
          email: 'member-b@example.com',
          groupId: 'g1',
        ),
        now: () => DateTime(2026, 11, 9),
      );
      await payments.submitPayment(
        groupId: 'g1',
        periodId: '2026-11',
        method: PaymentMethod.cash,
        reference: 'B-REFERENCE',
      );
      expect(
        (await transactions.getTransactions(
          groupId: 'g1',
        )).any((entry) => entry.memberName == 'Member B'),
        isTrue,
      );
      expect(
        () => MockTransactionsRepository(
          latency: Duration.zero,
          store: store,
          groups: groupsWith(entries: const []),
        ),
        throwsArgumentError,
      );
    });

    test('throws GroupAccessException for unknown groupId', () async {
      final repo = MockTransactionsRepository(latency: Duration.zero);
      expect(
        () => repo.getTransactions(groupId: 'unknown-group'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        () =>
            repo.getTransaction(groupId: 'unknown-group', transactionId: 'e01'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test(
      'default data yields 14 records newest first with correct member details and signs',
      () async {
        final repo = MockTransactionsRepository(latency: Duration.zero);
        final transactions = await repo.getTransactions(groupId: 'g1');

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
      final repo = MockTransactionsRepository(latency: Duration.zero);

      final found = await repo.getTransaction(
        groupId: 'g1',
        transactionId: 'e01',
      );
      expect(found, isNotNull);
      expect(found!.id, equals('e01'));
      expect(found.title, equals("Nirvan's contribution"));
      expect(found.memberName, equals('Nirvan'));
      expect(found.paymentMethod, equals(PaymentMethod.esewa));

      final notFound = await repo.getTransaction(
        groupId: 'g1',
        transactionId: 'unknown_id',
      );
      expect(notFound, isNull);
    });

    test(
      'reversal records link both entries and reverse their signed effect',
      () async {
        final original = MockLedgerEntry(
          id: 'expense-original',
          kind: ActivityKind.expense,
          title: 'Original expense',
          occurredAt: DateTime(2026, 10, 30),
          magnitudePaisa: 50000,
          status: PaymentStatus.verified,
        );
        final reversal = MockLedgerEntry(
          id: 'expense-reversal',
          kind: ActivityKind.expense,
          title: 'Reversal: Original expense',
          occurredAt: DateTime(2026, 11, 5),
          magnitudePaisa: 50000,
          status: PaymentStatus.verified,
          reversesEntryId: original.id,
        );
        final customStore = MockGroupStore(
          groups: groupsWith(entries: [original, reversal]),
        );
        final repo = MockTransactionsRepository(
          latency: Duration.zero,
          store: customStore,
        );

        final records = await repo.getTransactions(groupId: 'g1');
        final originalRecord = records.singleWhere(
          (record) => record.id == original.id,
        );
        final reversalRecord = records.singleWhere(
          (record) => record.id == reversal.id,
        );
        expect(originalRecord.reversedByTransactionId, reversal.id);
        expect(originalRecord.isReversal, isFalse);
        expect(originalRecord.signedAmount, Money.rupees(-500));
        expect(reversalRecord.reversesTransactionId, original.id);
        expect(reversalRecord.isReversal, isTrue);
        expect(reversalRecord.signedAmount, Money.rupees(500));

        final detail = await repo.getTransaction(
          groupId: 'g1',
          transactionId: original.id,
        );
        expect(detail!.reversedByTransactionId, reversal.id);
      },
    );

    test(
      'transaction records use value equality including reversal metadata',
      () async {
        final first = await MockTransactionsRepository(
          latency: Duration.zero,
        ).getTransaction(groupId: 'g1', transactionId: 'e10');
        final second = await MockTransactionsRepository(
          latency: Duration.zero,
        ).getTransaction(groupId: 'g1', transactionId: 'e10');

        expect(first, equals(second));
        expect(first.hashCode, equals(second.hashCode));
      },
    );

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

      final customStore = MockGroupStore(
        groups: groupsWith(entries: customEntries),
      );
      final repo = MockTransactionsRepository(
        latency: Duration.zero,
        store: customStore,
      );

      final list = await repo.getTransactions(groupId: 'g1');
      expect(list.length, equals(1));
      expect(list.first.id, equals('custom_1'));
      expect(list.first.countsTowardVerifiedBalance, isFalse);
      expect(list.first.memberName, equals('Nirvan'));

      final emptyStore = MockGroupStore(groups: groupsWith(entries: []));
      final emptyRepo = MockTransactionsRepository(
        latency: Duration.zero,
        store: emptyStore,
      );
      final emptyList = await emptyRepo.getTransactions(groupId: 'g1');
      expect(emptyList, isEmpty);
    });

    test(
      'RECONCILIATION: transactions verified sum equals dashboard verifiedBalance and pending matches',
      () async {
        final txRepo = MockTransactionsRepository(latency: Duration.zero);
        final dashRepo = MockDashboardRepository(latency: Duration.zero);

        final transactions = await txRepo.getTransactions(groupId: 'g1');
        final summary = await dashRepo.getDashboardSummary(groupId: 'g1');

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
