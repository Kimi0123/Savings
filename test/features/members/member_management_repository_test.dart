import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/member_removal_blocked_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  MockMembersRepository repository(
    MockGroupStore store,
    AuthUser? Function() user,
  ) => MockMembersRepository(
    latency: Duration.zero,
    groups: store.groups,
    store: store,
    currentUser: user,
    currentUserId: () => user()?.id,
    now: () => DateTime(2026, 11, 7),
  );

  test('owner assigns Sita treasurer and records the change', () async {
    final store = MockGroupStore();
    final repo = repository(store, () => owner);

    await repo.setTreasurerRole(
      groupId: 'g1',
      memberId: 'm2',
      isTreasurer: true,
    );

    expect(store.groups['g1']!.findMember('m2')!.roles, {
      GroupRole.member,
      GroupRole.treasurer,
    });
    expect(store.auditLog, hasLength(1));
    expect(store.auditLog.single.action, 'member.role.treasurer.added');
    expect(store.auditLog.single.field, 'member:m2');
    expect(store.auditLog.single.before, 'member');
    expect(store.auditLog.single.after, 'member,treasurer');
  });

  test(
    'last treasurer cannot be removed and failed changes are not audited',
    () async {
      final store = MockGroupStore();
      final repo = repository(store, () => owner);

      await expectLater(
        repo.setTreasurerRole(
          groupId: 'g1',
          memberId: 'm1',
          isTreasurer: false,
        ),
        throwsA(
          isA<MemberRemovalBlockedException>().having(
            (error) => error.reason,
            'reason',
            MemberRemovalBlockReason.lastTreasurer,
          ),
        ),
      );

      expect(store.auditLog, isEmpty);
      expect(
        store.groups['g1']!.findMember('m1')!.roles,
        contains(GroupRole.treasurer),
      );
    },
  );

  test('non-owner cannot manage members', () async {
    final store = MockGroupStore();
    const member = AuthUser(
      id: 'u-member',
      name: 'Member',
      email: 'member@example.com',
      groupId: 'g1',
    );
    final group = store.groups['g1']!;
    store.groups['g1'] = MockGroupData(
      id: group.id,
      name: group.name,
      expectedPaisa: group.expectedPaisa,
      dueDay: group.dueDay,
      createdAt: group.createdAt,
      roster: [
        ...group.roster,
        MockRosterMember(
          id: 'm5',
          name: member.name,
          roles: const {GroupRole.member},
          joinedAt: DateTime(2026, 11, 7),
          expectedPaisa: group.expectedPaisa,
          userId: member.id,
        ),
      ],
      entries: group.entries,
    );
    final repo = repository(store, () => member);

    await expectLater(
      repo.setTreasurerRole(groupId: 'g1', memberId: 'm2', isTreasurer: true),
      throwsA(isA<PermissionDeniedException>()),
    );
    await expectLater(
      repo.removeMember(groupId: 'g1', memberId: 'm2'),
      throwsA(isA<PermissionDeniedException>()),
    );
  });

  test('removal soft-deletes Sita while ledger totals remain intact', () async {
    final store = MockGroupStore();
    final repo = repository(store, () => owner);

    await repo.removeMember(groupId: 'g1', memberId: 'm2');

    expect((await repo.getMembers(groupId: 'g1')).map((member) => member.id), [
      'm1',
      'm3',
      'm4',
    ]);
    expect(await repo.getMemberDetail(groupId: 'g1', memberId: 'm2'), isNull);
    final dashboard = await MockDashboardRepository(
      latency: Duration.zero,
      groups: store.groups,
    ).getDashboardSummary(groupId: 'g1');
    expect(dashboard.verifiedBalance, Money.rupees(7300));
    expect(dashboard.pendingAmount, Money.rupees(700));
    expect(dashboard.monthlyTarget, Money.rupees(2100));
    expect(dashboard.verifiedThisPeriod, Money.rupees(1400));
    expect(
      dashboard.members.where((member) => member.status.name == 'verified'),
      hasLength(2),
    );
    expect(store.auditLog.single.action, 'member.removed');
    expect(store.auditLog.single.before, 'active');
    expect(store.auditLog.single.after, 'left');
  });

  test('pending payment and owner removal are blocked', () async {
    final store = MockGroupStore();
    final repo = repository(store, () => owner);

    await expectLater(
      repo.removeMember(groupId: 'g1', memberId: 'm4'),
      throwsA(
        isA<MemberRemovalBlockedException>().having(
          (error) => error.reason,
          'reason',
          MemberRemovalBlockReason.pendingPayments,
        ),
      ),
    );
    await expectLater(
      repo.removeMember(groupId: 'g1', memberId: 'm1'),
      throwsA(
        isA<MemberRemovalBlockedException>().having(
          (error) => error.reason,
          'reason',
          MemberRemovalBlockReason.isOwner,
        ),
      ),
    );
    expect(store.auditLog, isEmpty);
  });
}
