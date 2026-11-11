import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  final g2 = MockGroupData(
    id: 'g2',
    name: 'Pokhara Walkers',
    expectedPaisa: 450 * 100,
    dueDay: 12,
    createdAt: DateTime(2026, 10, 1),
    roster: [
      MockRosterMember(
        id: 'g2m1',
        name: 'Asha',
        roles: const {GroupRole.member},
        joinedAt: DateTime(2026, 10, 1),
        expectedPaisa: 450 * 100,
        userId: 'u-g2',
      ),
    ],
    entries: const [],
  );
  final groups = {...kMockGroups, 'g2': g2};

  group('tenant isolation', () {
    final store = MockGroupStore(groups: groups);
    final dashboard = MockDashboardRepository(
      latency: Duration.zero,
      groups: groups,
    );
    final members = MockMembersRepository(
      latency: Duration.zero,
      groups: groups,
    );
    final transactions = MockTransactionsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
    );
    final updates = MockUpdatesRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => const AuthUser(
        id: 'u-g2',
        name: 'Asha',
        email: 'asha@example.com',
        groupId: 'g2',
      ),
      now: () => DateTime(2026, 11, 6),
    );
    final profile = MockProfileRepository(
      latency: Duration.zero,
      groups: groups,
      currentUserId: () => 'u-g2',
    );
    final groupRepository = MockGroupsRepository(
      latency: Duration.zero,
      groups: groups,
    );

    test('g2 reads only its empty ledger and roster', () async {
      final summary = await dashboard.getDashboardSummary(groupId: 'g2');
      expect(summary.groupName, 'Pokhara Walkers');
      expect(summary.verifiedBalance, const Money.zero());
      expect(summary.pendingAmount, const Money.zero());
      expect(summary.verifiedThisPeriod, const Money.zero());
      expect(summary.monthlyTarget, const Money.paisa(450 * 100));
      expect(summary.recentActivity, isEmpty);
      expect(summary.balanceHistory, isEmpty);

      expect((await members.getMembers(groupId: 'g2')).map((m) => m.id), [
        'g2m1',
      ]);
      expect(
        await members.getMemberDetail(groupId: 'g2', memberId: 'm4'),
        isNull,
      );
      expect(
        await members.getMemberDetail(groupId: 'g1', memberId: 'g2m1'),
        isNull,
      );
      expect(await transactions.getTransactions(groupId: 'g2'), isEmpty);
      expect(
        await transactions.getTransaction(groupId: 'g2', transactionId: 'e14'),
        isNull,
      );
      final g2Updates = await updates.getUpdates(groupId: 'g2');
      expect(g2Updates.map((item) => item.id), ['due-2026-11']);
      expect(g2Updates.map((item) => item.title), ['Contributions due 12 Nov']);
      for (final update in g2Updates) {
        for (final forbidden in [
          'Hari',
          'Himalayan Crew',
          'NPR 500',
          'NPR 100',
          'NPR 700',
        ]) {
          expect(update.title, isNot(contains(forbidden)));
          expect(update.body, isNot(contains(forbidden)));
        }
      }
      expect(
        (await profile.getProfile(groupId: 'g2')).groupName,
        'Pokhara Walkers',
      );
      expect((await groupRepository.getGroup(groupId: 'g2')).memberCount, 1);
    });

    test('unknown group is rejected by every repository', () async {
      expect(
        dashboard.getDashboardSummary(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        members.getMembers(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        transactions.getTransactions(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        updates.getUpdates(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        profile.getProfile(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
      expect(
        groupRepository.getGroup(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('g1 dashboard remains unchanged', () async {
      final summary = await dashboard.getDashboardSummary(groupId: 'g1');
      expect(summary.verifiedBalance, const Money.paisa(7300 * 100));
      expect(summary.pendingAmount, const Money.paisa(700 * 100));
      expect(summary.verifiedThisPeriod, const Money.paisa(2100 * 100));
    });
  });
}
