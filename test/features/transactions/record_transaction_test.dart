import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/domain/transaction_recording_exception.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  final now = DateTime(2026, 11, 20);

  MockTransactionsRepository repository(
    MockGroupStore store, {
    String? userId = 'u-demo',
  }) => MockTransactionsRepository(
    latency: Duration.zero,
    store: store,
    groups: store.groups,
    currentUser: () => userId == null
        ? null
        : AuthUser(
            id: userId,
            name: 'Test user',
            email: '$userId@example.com',
            groupId: 'g1',
          ),
    now: () => now,
  );

  Future<void> expectCode(
    Future<void> Function() operation,
    TransactionRecordingErrorCode code,
  ) async {
    await expectLater(
      operation(),
      throwsA(
        isA<TransactionRecordingException>().having(
          (error) => error.code,
          'code',
          code,
        ),
      ),
    );
  }

  group('MockTransactionsRepository record and reverse', () {
    test(
      'records verified interest and expense; prevents negative balance',
      () async {
        final store = MockGroupStore();
        final repo = repository(store);

        final expense = await repo.recordTransaction(
          groupId: 'g1',
          kind: ActivityKind.expense,
          amount: Money.rupees(1000),
          occurredAt: DateTime(2026, 11, 15),
          title: '  Supplies  ',
          note: '  For the group  ',
        );
        final interest = await repo.recordTransaction(
          groupId: 'g1',
          kind: ActivityKind.interest,
          amount: Money.rupees(50),
          occurredAt: DateTime(2026, 11, 16),
          title: 'Bank interest',
        );

        expect(expense.title, 'Supplies');
        expect(expense.note, 'For the group');
        expect(expense.status, PaymentStatus.verified);
        expect(expense.signedAmount, Money.rupees(-1000));
        expect(interest.signedAmount, Money.rupees(50));
        expect(identical(repo.groups, store.groups), isTrue);
        expect(
          store.groups['g1']!.entries.where((entry) => entry.id == expense.id),
          hasLength(1),
        );
        await expectCode(
          () => repo
              .recordTransaction(
                groupId: 'g1',
                kind: ActivityKind.expense,
                amount: Money.rupees(100000),
                occurredAt: DateTime(2026, 11, 17),
                title: 'Too expensive',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.insufficientBalance,
        );
        expect(
          store.groups['g1']!.entries.any(
            (entry) => entry.title == 'Too expensive',
          ),
          isFalse,
        );
      },
    );

    test(
      'reverses verified expenses and interest without editing originals',
      () async {
        final store = MockGroupStore();
        final repo = repository(store);
        final originalExpense = store.groups['g1']!.entries.singleWhere(
          (entry) => entry.id == 'e10',
        );
        final originalInterest = store.groups['g1']!.entries.singleWhere(
          (entry) => entry.id == 'e09',
        );

        final expenseReversal = await repo.reverseTransaction(
          groupId: 'g1',
          transactionId: 'e10',
          reason: 'Corrected duplicate entry',
        );
        final interestReversal = await repo.reverseTransaction(
          groupId: 'g1',
          transactionId: 'e09',
          reason: 'Interest was entered twice',
        );

        expect(expenseReversal.isReversal, isTrue);
        expect(expenseReversal.reversesTransactionId, 'e10');
        expect(expenseReversal.signedAmount, Money.rupees(500));
        expect(interestReversal.signedAmount, Money.rupees(-100));
        expect(
          store.groups['g1']!.entries.singleWhere((entry) => entry.id == 'e10'),
          same(originalExpense),
        );
        expect(
          store.groups['g1']!.entries.singleWhere((entry) => entry.id == 'e09'),
          same(originalInterest),
        );
        final records = await repo.getTransactions(groupId: 'g1');
        expect(
          records
              .singleWhere((record) => record.id == 'e10')
              .reversedByTransactionId,
          expenseReversal.id,
        );
        await expectCode(
          () => repo
              .reverseTransaction(
                groupId: 'g1',
                transactionId: 'e10',
                reason: 'Duplicate reversal',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.alreadyReversed,
        );
        await expectCode(
          () => repo
              .reverseTransaction(
                groupId: 'g1',
                transactionId: 'e01',
                reason: 'Contribution is not reversible',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.notReversible,
        );
      },
    );

    test(
      'blocks reversing an inflow that would make the balance negative',
      () async {
        final store = MockGroupStore();
        final group = store.groups['g1']!;
        store.groups['g1'] = MockGroupData(
          id: group.id,
          name: group.name,
          expectedPaisa: group.expectedPaisa,
          dueDay: group.dueDay,
          createdAt: group.createdAt,
          roster: group.roster,
          entries: [
            MockLedgerEntry(
              id: 'only-interest',
              kind: ActivityKind.interest,
              title: 'Interest',
              occurredAt: DateTime(2026, 11, 1),
              magnitudePaisa: 10000,
              status: PaymentStatus.verified,
            ),
            MockLedgerEntry(
              id: 'matching-expense',
              kind: ActivityKind.expense,
              title: 'Expense',
              occurredAt: DateTime(2026, 11, 2),
              magnitudePaisa: 10000,
              status: PaymentStatus.verified,
            ),
          ],
        );

        await expectCode(
          () => repository(store)
              .reverseTransaction(
                groupId: 'g1',
                transactionId: 'only-interest',
                reason: 'Correct interest',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.insufficientBalance,
        );
        expect(
          store.groups['g1']!.entries.any(
            (entry) => entry.reversesEntryId == 'only-interest',
          ),
          isFalse,
        );
      },
    );

    test(
      'authorizes active Treasurers and rejects invalid tenant or input',
      () async {
        final store = MockGroupStore();
        final base = store.groups['g1']!;

        final noSession = repository(store, userId: null);
        await expectLater(
          noSession.recordTransaction(
            groupId: 'g1',
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            occurredAt: now,
            title: 'Interest',
          ),
          throwsA(isA<GroupAccessException>()),
        );
        await expectLater(
          repository(store, userId: 'u-unknown').recordTransaction(
            groupId: 'g1',
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            occurredAt: now,
            title: 'Interest',
          ),
          throwsA(isA<GroupAccessException>()),
        );
        final foreignEntry = MockLedgerEntry(
          id: 'foreign-entry',
          kind: ActivityKind.expense,
          title: 'Foreign expense',
          occurredAt: DateTime(2026, 11, 1),
          magnitudePaisa: 100,
          status: PaymentStatus.verified,
        );
        store.groups['g2'] = MockGroupData(
          id: 'g2',
          name: 'Other group',
          expectedPaisa: 70000,
          dueDay: 5,
          createdAt: DateTime(2026, 9, 1),
          roster: const [],
          entries: [foreignEntry],
        );
        await expectCode(
          () => repository(store)
              .reverseTransaction(
                groupId: 'g1',
                transactionId: 'foreign-entry',
                reason: 'Foreign group entry',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.notFound,
        );
        await expectLater(
          repository(store).recordTransaction(
            groupId: 'unknown-group',
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            occurredAt: now,
            title: 'Interest',
          ),
          throwsA(isA<GroupAccessException>()),
        );
        final inactiveRoster = base.roster
            .map(
              (member) =>
                  member.id == 'm1' ? member.copyWith(leftAt: now) : member,
            )
            .toList();
        store.groups['g1'] = MockGroupData(
          id: base.id,
          name: base.name,
          expectedPaisa: base.expectedPaisa,
          dueDay: base.dueDay,
          createdAt: base.createdAt,
          roster: inactiveRoster,
          entries: base.entries,
        );
        await expectLater(
          repository(store).recordTransaction(
            groupId: 'g1',
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            occurredAt: now,
            title: 'Interest',
          ),
          throwsA(isA<GroupAccessException>()),
        );

        final nonTreasurerStore = MockGroupStore();
        final nonTreasurerBase = nonTreasurerStore.groups['g1']!;
        nonTreasurerStore.groups['g1'] = MockGroupData(
          id: nonTreasurerBase.id,
          name: nonTreasurerBase.name,
          expectedPaisa: nonTreasurerBase.expectedPaisa,
          dueDay: nonTreasurerBase.dueDay,
          createdAt: nonTreasurerBase.createdAt,
          roster: [
            ...nonTreasurerBase.roster,
            MockRosterMember(
              id: 'm-sita-user',
              name: 'Sita',
              roles: {GroupRole.member},
              joinedAt: DateTime(2026, 9, 1),
              expectedPaisa: 70000,
              userId: 'u-sita',
            ),
          ],
          entries: nonTreasurerBase.entries,
        );
        await expectLater(
          repository(nonTreasurerStore, userId: 'u-sita').recordTransaction(
            groupId: 'g1',
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            occurredAt: now,
            title: 'Interest',
          ),
          throwsA(isA<PermissionDeniedException>()),
        );
        final ownerOnlyStore = MockGroupStore();
        final ownerOnlyGroup = ownerOnlyStore.groups['g1']!;
        ownerOnlyStore.groups['g1'] = MockGroupData(
          id: ownerOnlyGroup.id,
          name: ownerOnlyGroup.name,
          expectedPaisa: ownerOnlyGroup.expectedPaisa,
          dueDay: ownerOnlyGroup.dueDay,
          createdAt: ownerOnlyGroup.createdAt,
          roster: ownerOnlyGroup.roster
              .map(
                (member) => member.id == 'm1'
                    ? member.copyWith(roles: const {GroupRole.owner})
                    : member,
              )
              .toList(),
          entries: ownerOnlyGroup.entries,
        );
        await expectLater(
          repository(ownerOnlyStore).recordTransaction(
            groupId: 'g1',
            kind: ActivityKind.interest,
            amount: Money.rupees(1),
            occurredAt: now,
            title: 'Interest',
          ),
          throwsA(isA<PermissionDeniedException>()),
        );

        final ownerRepo = repository(nonTreasurerStore);
        await expectLater(
          ownerRepo.reverseTransaction(
            groupId: 'g1',
            transactionId: 'foreign-transaction-id',
            reason: 'Unknown transaction',
          ),
          throwsA(
            isA<TransactionRecordingException>().having(
              (error) => error.code,
              'code',
              TransactionRecordingErrorCode.notFound,
            ),
          ),
        );
        await expectCode(
          () => ownerRepo
              .recordTransaction(
                groupId: 'g1',
                kind: ActivityKind.withdrawal,
                amount: Money.rupees(1),
                occurredAt: now,
                title: 'Not allowed',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.invalidInput,
        );
        await expectCode(
          () => ownerRepo
              .recordTransaction(
                groupId: 'g1',
                kind: ActivityKind.interest,
                amount: Money.rupees(1),
                occurredAt: now.subtract(const Duration(days: 367)),
                title: 'Old interest',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.invalidInput,
        );
        await expectCode(
          () => ownerRepo
              .recordTransaction(
                groupId: 'g1',
                kind: ActivityKind.expense,
                amount: const Money.zero(),
                occurredAt: now,
                title: 'X',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.invalidInput,
        );
        await expectCode(
          () => ownerRepo
              .recordTransaction(
                groupId: 'g1',
                kind: ActivityKind.expense,
                amount: Money.rupees(1),
                occurredAt: now.add(const Duration(days: 1)),
                title: 'Future expense',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.invalidInput,
        );
        await expectCode(
          () => ownerRepo
              .reverseTransaction(
                groupId: 'g1',
                transactionId: 'e09',
                reason: '  ',
              )
              .then((_) {}),
          TransactionRecordingErrorCode.invalidInput,
        );
      },
    );

    test(
      'ledger-derived dashboard remains reconciled after recording',
      () async {
        final store = MockGroupStore();
        final repo = repository(store);
        final beforeEntries = List<MockLedgerEntry>.of(
          store.groups['g1']!.entries,
        );
        final recordedExpense = await repo.recordTransaction(
          groupId: 'g1',
          kind: ActivityKind.expense,
          amount: Money.rupees(300),
          occurredAt: DateTime(2026, 11, 17),
          title: 'Group supplies',
        );
        await repo.recordTransaction(
          groupId: 'g1',
          kind: ActivityKind.interest,
          amount: Money.rupees(50),
          occurredAt: DateTime(2026, 11, 18),
          title: 'Interest received',
        );

        final summary = await MockDashboardRepository(
          latency: Duration.zero,
          groups: store.groups,
        ).getDashboardSummary(groupId: 'g1');
        final verifiedEntries = store.groups['g1']!.entries.where(
          (entry) => entry.status == PaymentStatus.verified,
        );
        final signedTotal = verifiedEntries.fold<int>(
          0,
          (total, entry) => total + signedPaisa(entry),
        );
        expect(summary.verifiedBalance, Money.paisa(signedTotal));
        expect(summary.verifiedBalance, Money.rupees(7050));
        expect(recordedExpense.signedAmount, Money.rupees(-300));
        expect(
          summary.balanceHistory.last.verifiedBalanceAtMonthEnd,
          Money.rupees(7050),
        );
        expect(
          store.groups['g1']!.entries.take(beforeEntries.length),
          beforeEntries,
        );
      },
    );

    test('records and reversals append audit entries in order', () async {
      final store = MockGroupStore();
      final repo = repository(store);
      final recorded = await repo.recordTransaction(
        groupId: 'g1',
        kind: ActivityKind.expense,
        amount: Money.rupees(100),
        occurredAt: DateTime(2026, 11, 15),
        title: 'Test expense',
      );
      final reversal = await repo.reverseTransaction(
        groupId: 'g1',
        transactionId: recorded.id,
        reason: 'Entered in error',
      );

      expect(store.auditLog, hasLength(2));
      expect(store.auditLog.map((entry) => entry.action), [
        'transaction.recorded',
        'transaction.reversed',
      ]);
      expect(store.auditLog.first.groupId, 'g1');
      expect(store.auditLog.first.actorUserId, 'u-demo');
      expect(store.auditLog.first.field, 'transaction:${recorded.id}');
      expect(store.auditLog.first.before, 'none');
      expect(store.auditLog.first.after, 'verified');
      expect(store.auditLog.last.field, 'transaction:${reversal.id}');
      expect(store.auditLog.last.before, 'none');
      expect(store.auditLog.last.after, recorded.id);
    });

    test('recording exceptions reveal only stable codes, never ids', () async {
      final store = MockGroupStore();
      final repo = repository(store);
      TransactionRecordingException? exception;
      try {
        await repo.reverseTransaction(
          groupId: 'g1',
          transactionId: 'sensitive-ledger-id',
          reason: 'Reason',
        );
      } on TransactionRecordingException catch (error) {
        exception = error;
      }

      expect(exception, isNotNull);
      expect(exception.toString(), 'notFound');
      expect(exception.toString(), isNot(contains('sensitive-ledger-id')));
    });

    test('new transaction domain and data code use no floating-point money', () {
      final sourceFiles = [
        File(
          'lib/features/transactions/domain/transaction_recording_exception.dart',
        ),
        File('lib/features/transactions/domain/transaction_validators.dart'),
        File(
          'lib/features/transactions/domain/repositories/transactions_repository.dart',
        ),
        File(
          'lib/features/transactions/data/repositories/mock_transactions_repository.dart',
        ),
      ];
      for (final file in sourceFiles) {
        expect(file.readAsStringSync(), isNot(contains('double')));
      }
    });
  });
}
