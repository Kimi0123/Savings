import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/group_creation_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  MockGroupsRepository repository(MockGroupStore store, AuthUser? user) =>
      MockGroupsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => user,
        now: () => DateTime(2026, 11, 6),
      );

  test('creates one-owner group with empty ledger', () async {
    final store = MockGroupStore(membershipByUserId: {});
    const user = AuthUser(id: 'u-new', name: 'Asha', email: 'a@example.com');
    final group = await repository(store, user).createGroup(
      name: 'Pokhara Walkers',
      monthlyContribution: const Money.paisa(45000),
      dueDay: 12,
    );
    final data = store.groups[group.id]!;
    expect(group.memberCount, 1);
    expect(data.entries, isEmpty);
    expect(data.roster.single.roles, {GroupRole.owner, GroupRole.treasurer});
    expect(store.membershipByUserId[user.id], group.id);
  });

  test('rejects second creation and unauthenticated creation', () async {
    final store = MockGroupStore(membershipByUserId: {});
    const user = AuthUser(id: 'u-new', name: 'Asha', email: 'a@example.com');
    final repo = repository(store, user);
    await repo.createGroup(
      name: 'First',
      monthlyContribution: const Money.paisa(100),
      dueDay: 1,
    );
    expect(
      repo.createGroup(
        name: 'Second',
        monthlyContribution: const Money.paisa(100),
        dueDay: 1,
      ),
      throwsA(isA<GroupCreationException>()),
    );
    expect(
      repository(store, null).createGroup(
        name: 'None',
        monthlyContribution: const Money.paisa(100),
        dueDay: 1,
      ),
      throwsA(isA<GroupAccessException>()),
    );
  });
}
