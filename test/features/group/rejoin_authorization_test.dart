import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );
  final now = DateTime(2026, 11, 10);

  test(
    'remove-and-rejoin keeps authorization unique and preserves ledger totals',
    () async {
      final store = MockGroupStore();
      final auth = MockAuthRepository(latency: Duration.zero, store: store);
      final member = await auth.register(
        name: 'Member B',
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      final dashboard = MockDashboardRepository(
        latency: Duration.zero,
        groups: store.groups,
      );
      final initialSummary = await dashboard.getDashboardSummary(groupId: 'g1');
      expect(initialSummary.verifiedBalance, Money.rupees(7300));
      expect(initialSummary.pendingAmount, Money.rupees(700));

      final memberInvitations = MockInvitationsRepository(
        store: store,
        currentUser: () => member,
        now: () => now,
        latency: Duration.zero,
      );
      await memberInvitations.acceptInvitation(code: 'HIMA2345');
      final firstMember = store.groups['g1']!.roster.singleWhere(
        (rosterMember) => rosterMember.userId == member.id,
      );

      final ownerMembers = MockMembersRepository(
        latency: Duration.zero,
        groups: store.groups,
        store: store,
        currentUser: () => owner,
        currentUserId: () => owner.id,
        now: () => now,
      );
      await ownerMembers.removeMember(groupId: 'g1', memberId: firstMember.id);

      final ownerCodes = ['NEWA2345', 'NEWA2346'];
      var ownerCodeIndex = 0;
      final ownerInvitations = MockInvitationsRepository(
        store: store,
        currentUser: () => owner,
        now: () => now,
        codeGenerator: () => ownerCodes[ownerCodeIndex++],
        latency: Duration.zero,
      );
      final invitation = await ownerInvitations.createInvitation(groupId: 'g1');
      final secondJoin = await memberInvitations.acceptInvitation(
        code: invitation.code,
      );

      final memberEntries = store.groups['g1']!.roster
          .where((rosterMember) => rosterMember.userId == member.id)
          .toList();
      expect(memberEntries, hasLength(2));
      expect(memberEntries[0].id, isNot(memberEntries[1].id));
      expect(memberEntries[0].leftAt, isNotNull);
      expect(memberEntries[1].leftAt, isNull);
      expect(secondJoin.memberCount, store.groups['g1']!.activeRoster.length);

      await expectLater(
        memberInvitations.getInvitations(groupId: 'g1'),
        throwsA(isA<PermissionDeniedException>()),
      );
      await expectLater(
        memberInvitations.createInvitation(groupId: 'g1'),
        throwsA(isA<PermissionDeniedException>()),
      );
      final memberGroups = MockGroupsRepository(
        latency: Duration.zero,
        groups: store.groups,
        store: store,
        currentUser: () => member,
        now: () => now,
      );
      await expectLater(
        memberGroups.updateGroupSettings(
          groupId: 'g1',
          name: 'Unauthorized change',
          dueDay: 6,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      expect(await ownerInvitations.getInvitations(groupId: 'g1'), isNotEmpty);
      expect(await ownerInvitations.createInvitation(groupId: 'g1'), isNotNull);
      final ownerGroups = MockGroupsRepository(
        latency: Duration.zero,
        groups: store.groups,
        store: store,
        currentUser: () => owner,
        now: () => now,
      );
      expect(
        await ownerGroups.updateGroupSettings(
          groupId: 'g1',
          name: 'Himalayan Crew',
          dueDay: 5,
        ),
        isNotNull,
      );

      final finalSummary = await dashboard.getDashboardSummary(groupId: 'g1');
      expect(finalSummary.verifiedBalance, initialSummary.verifiedBalance);
      expect(finalSummary.pendingAmount, initialSummary.pendingAmount);
      expect(finalSummary.verifiedBalance, Money.rupees(7300));
      expect(finalSummary.pendingAmount, Money.rupees(700));
    },
  );
}
