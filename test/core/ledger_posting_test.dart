import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/ledger_posting_exception.dart';
import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/mock/ledger_posting.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

void main() {
  test('posts supported kinds, audit data, and unique ids across groups', () {
    final store = MockGroupStore();
    final initialEntries = List.of(store.groups['g1']!.entries);
    final initialAudit = List.of(store.auditLog);
    final first = postVerifiedEntry(
      store: store,
      groupId: 'g1',
      kind: ActivityKind.interest,
      magnitudePaisa: 10000,
      occurredAt: DateTime(2026, 11, 9),
      postedAt: DateTime(2026, 11, 10),
      title: 'Interest',
      actorUserId: 'u-demo',
      auditAction: 'test.interest',
      auditField: 'entry:',
      auditBefore: 'none',
      auditAfter: (posted) => 'posted:${posted.id}',
    );
    final second = postVerifiedEntry(
      store: store,
      groupId: 'g1',
      kind: ActivityKind.expense,
      magnitudePaisa: 10000,
      occurredAt: DateTime(2026, 11, 9),
      postedAt: DateTime(2026, 11, 10),
      title: 'Expense',
      method: PaymentMethod.cash,
      actorUserId: 'u-demo',
      auditAction: 'test.expense',
      auditField: 'entry:',
      auditBefore: 'none',
      auditAfter: (_) => 'verified',
    );
    final third = postVerifiedEntry(
      store: store,
      groupId: 'g1',
      kind: ActivityKind.withdrawal,
      magnitudePaisa: 10000,
      occurredAt: DateTime(2026, 11, 9),
      postedAt: DateTime(2026, 11, 10),
      title: 'Withdrawal',
      actorUserId: 'u-demo',
      auditAction: 'test.withdrawal',
      auditField: 'entry:',
      auditBefore: 'none',
      auditAfter: (_) => 'verified',
    );
    expect({first.id, second.id, third.id}.length, 3);
    expect(store.auditLog.last.field, 'entry:${third.id}');
    expect(store.auditLog.last.after, 'verified');
    expect(store.auditLog.last.at, DateTime(2026, 11, 10));
    expect(third.occurredAt, DateTime(2026, 11, 9));
    expect(store.groups['g1']!.entries.last.status, PaymentStatus.verified);
    expect(store.groups['g1']!.entries.length, initialEntries.length + 3);
    expect(store.auditLog.length, initialAudit.length + 3);
  });

  test(
    'rejects a post that would make the verified balance negative and leaves store unchanged',
    () {
      final store = MockGroupStore();
      final initialEntries = List.of(store.groups['g1']!.entries);
      final initialAudit = List.of(store.auditLog);
      expect(
        () => postVerifiedEntry(
          store: store,
          groupId: 'g1',
          kind: ActivityKind.withdrawal,
          magnitudePaisa: 730000 + 1,
          occurredAt: DateTime(2026, 11, 9),
          postedAt: DateTime(2026, 11, 10),
          title: 'Too much',
          actorUserId: 'u-demo',
          auditAction: 'test.rejected',
          auditField: 'entry:',
          auditBefore: 'none',
          auditAfter: (_) => 'verified',
        ),
        throwsA(
          isA<LedgerPostingException>().having(
            (error) => error.code,
            'code',
            LedgerPostingErrorCode.insufficientBalance,
          ),
        ),
      );
      expect(store.auditLog, isEmpty);
      expect(store.groups['g1']!.entries, equals(initialEntries));
      expect(store.auditLog, equals(initialAudit));
    },
  );

  test(
    'success appends exactly one entry and one audit entry with preserved timestamps',
    () {
      final store = MockGroupStore();
      final initialEntryCount = store.groups['g1']!.entries.length;
      final initialAuditCount = store.auditLog.length;
      final occurred = DateTime(2026, 11, 1);
      final posted = DateTime(2026, 11, 12, 14, 30);

      final result = postVerifiedEntry(
        store: store,
        groupId: 'g1',
        kind: ActivityKind.interest,
        magnitudePaisa: 5000,
        occurredAt: occurred,
        postedAt: posted,
        title: 'Monthly bank interest',
        actorUserId: 'u-demo',
        auditAction: 'transaction.recorded',
        auditField: 'transaction:',
        auditBefore: 'none',
        auditAfter: (entry) => 'verified',
      );

      expect(store.groups['g1']!.entries.length, initialEntryCount + 1);
      expect(store.auditLog.length, initialAuditCount + 1);
      expect(result.occurredAt, occurred);
      expect(store.auditLog.last.at, posted);
      expect(store.auditLog.last.field, 'transaction:${result.id}');
      expect(store.auditLog.last.actorUserId, 'u-demo');
    },
  );

  test(
    'reversal entry effect sign correctly affects verified balance calculation',
    () {
      final store = MockGroupStore();
      final expense = postVerifiedEntry(
        store: store,
        groupId: 'g1',
        kind: ActivityKind.expense,
        magnitudePaisa: 100000,
        occurredAt: DateTime(2026, 11, 2),
        postedAt: DateTime(2026, 11, 2),
        title: 'Expense',
        actorUserId: 'u-demo',
        auditAction: 'test.expense',
        auditField: 'entry:',
        auditBefore: 'none',
        auditAfter: (_) => 'verified',
      );
      expect(verifiedBalancePaisa(store.groups['g1']!.entries), 630000);

      final reversal = postVerifiedEntry(
        store: store,
        groupId: 'g1',
        kind: ActivityKind.expense,
        magnitudePaisa: 100000,
        occurredAt: DateTime(2026, 11, 3),
        postedAt: DateTime(2026, 11, 3),
        title: 'Reversal: Expense',
        reversesEntryId: expense.id,
        actorUserId: 'u-demo',
        auditAction: 'test.reversal',
        auditField: 'entry:',
        auditBefore: 'none',
        auditAfter: (_) => expense.id,
      );
      expect(verifiedBalancePaisa(store.groups['g1']!.entries), 730000);
      expect(reversal.reversesEntryId, expense.id);

      expect(
        () => postVerifiedEntry(
          store: store,
          groupId: 'g1',
          kind: ActivityKind.interest,
          magnitudePaisa: 730000 + 1,
          occurredAt: DateTime(2026, 11, 4),
          postedAt: DateTime(2026, 11, 4),
          title: 'Reversal: Interest',
          reversesEntryId: 'some-interest-id',
          actorUserId: 'u-demo',
          auditAction: 'test.reversal',
          auditField: 'entry:',
          auditBefore: 'none',
          auditAfter: (_) => 'reversed',
        ),
        throwsA(isA<LedgerPostingException>()),
      );
    },
  );

  test(
    'generates monotonic unique entry ids and audit ids across sequential calls',
    () {
      final store = MockGroupStore();
      final ids = <String>{};
      final auditIds = <String>{};
      for (var i = 0; i < 5; i++) {
        final entry = postVerifiedEntry(
          store: store,
          groupId: 'g1',
          kind: ActivityKind.interest,
          magnitudePaisa: 100,
          occurredAt: DateTime(2026, 11, 1),
          postedAt: DateTime(2026, 11, 1),
          title: 'Interest $i',
          actorUserId: 'u-demo',
          auditAction: 'test.interest',
          auditField: 'entry:',
          auditBefore: 'none',
          auditAfter: (_) => 'verified',
        );
        expect(ids.add(entry.id), isTrue);
        expect(auditIds.add(store.auditLog.last.id), isTrue);
      }
      expect(ids.length, 5);
      expect(auditIds.length, 5);
    },
  );

  test(
    'works with unmodifiable seed entry lists and avoids cross-group ids',
    () {
      final secondGroup = MockGroupData(
        id: 'g2',
        name: 'Second',
        expectedPaisa: 100,
        dueDay: 1,
        createdAt: DateTime(2026, 1, 1),
        roster: const [],
        entries: const [],
      );
      final store = MockGroupStore(groups: {...kMockGroups, 'g2': secondGroup});
      final first = postVerifiedEntry(
        store: store,
        groupId: 'g2',
        kind: ActivityKind.interest,
        magnitudePaisa: 1,
        occurredAt: DateTime(2026, 11, 9),
        postedAt: DateTime(2026, 11, 10),
        title: 'Interest',
        actorUserId: 'u-demo',
        auditAction: 'test',
        auditField: 'entry:',
        auditBefore: 'none',
        auditAfter: (_) => 'verified',
      );
      final second = postVerifiedEntry(
        store: store,
        groupId: 'g1',
        kind: ActivityKind.interest,
        magnitudePaisa: 1,
        occurredAt: DateTime(2026, 11, 9),
        postedAt: DateTime(2026, 11, 10),
        title: 'Interest',
        actorUserId: 'u-demo',
        auditAction: 'test',
        auditField: 'entry:',
        auditBefore: 'none',
        auditAfter: (_) => 'verified',
      );
      expect(first.id, isNot(second.id));
    },
  );
}
