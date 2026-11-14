import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/domain/reconciliation.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  test(
    'records matched and mismatched statement balances newest first',
    () async {
      final repository = MockReconciliationRepository(
        store: MockGroupStore(),
        latency: Duration.zero,
        currentUser: () => owner,
        now: () => DateTime(2026, 11, 10),
      );

      final matched = await repository.recordReconciliation(
        groupId: 'g1',
        statementDate: DateTime(2026, 10, 31),
        bankBalance: Money.rupees(5_200),
      );
      final mismatch = await repository.recordReconciliation(
        groupId: 'g1',
        statementDate: DateTime(2026, 10, 30),
        bankBalance: Money.rupees(5_000),
      );

      expect(matched.isMatched, isTrue);
      expect(mismatch.difference, Money.rupees(-200));
      final history = await repository.getReconciliations(groupId: 'g1');
      expect(history.map((item) => item.id), [mismatch.id, matched.id]);
    },
  );

  test('rejects duplicate dates and non-treasurer writes', () async {
    final store = MockGroupStore();
    final group = store.groups['g1']!;
    final sita = group.roster.firstWhere((member) => member.name == 'Sita');
    store.groups['g1'] = MockGroupData(
      id: group.id,
      name: group.name,
      expectedPaisa: group.expectedPaisa,
      dueDay: group.dueDay,
      createdAt: group.createdAt,
      entries: group.entries,
      roster: [
        for (final member in group.roster)
          member.id == sita.id
              ? MockRosterMember(
                  id: member.id,
                  name: member.name,
                  roles: member.roles,
                  joinedAt: member.joinedAt,
                  expectedPaisa: member.expectedPaisa,
                  userId: 'u-sita',
                  leftAt: member.leftAt,
                )
              : member,
      ],
    );
    final repository = MockReconciliationRepository(
      store: store,
      latency: Duration.zero,
      currentUser: () => owner,
      now: () => DateTime(2026, 11, 10),
    );
    await repository.recordReconciliation(
      groupId: 'g1',
      statementDate: DateTime(2026, 11, 10),
      bankBalance: Money.rupees(7_300),
    );
    await expectLater(
      repository.recordReconciliation(
        groupId: 'g1',
        statementDate: DateTime(2026, 11, 10),
        bankBalance: Money.rupees(7_300),
      ),
      throwsA(
        isA<ReconciliationException>().having(
          (error) => error.code,
          'code',
          ReconciliationErrorCode.alreadyRecorded,
        ),
      ),
    );
    final memberRepository = MockReconciliationRepository(
      store: store,
      latency: Duration.zero,
      currentUser: () => const AuthUser(
        id: 'u-sita',
        name: 'Sita',
        email: 'sita@example.com',
        groupId: 'g1',
      ),
      now: () => DateTime(2026, 11, 10),
    );
    await expectLater(
      memberRepository.recordReconciliation(
        groupId: 'g1',
        statementDate: DateTime(2026, 11, 9),
        bankBalance: Money.rupees(7_300),
      ),
      throwsA(isA<PermissionDeniedException>()),
    );
  });
}
