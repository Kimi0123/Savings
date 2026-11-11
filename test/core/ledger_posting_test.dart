import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/ledger_posting_exception.dart';
import 'package:broke_travelers/core/mock/ledger_posting.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

void main() {
  test('posts supported kinds, audit data, and unique ids across groups', () {
    final store = MockGroupStore();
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
  });

  test('rejects a post that would make the verified balance negative', () {
    final store = MockGroupStore();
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
  });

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
