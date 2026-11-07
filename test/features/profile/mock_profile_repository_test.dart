import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  group('MockProfileRepository', () {
    final repo = MockProfileRepository(latency: Duration.zero);

    test('derives profile for Nirvan as current user', () async {
      final profile = await repo.getProfile(groupId: 'g1');

      expect(profile.name, equals('Nirvan'));
      expect(profile.groupName, equals('Himalayan Crew'));
      expect(profile.roles, equals({GroupRole.owner, GroupRole.treasurer}));
      expect(profile.monthlyContribution, equals(Money.rupees(700)));
      expect(profile.dueDay, equals(kMockDueDate.day)); // 5
      expect(profile.memberCount, equals(kMockRoster.length)); // 4
      expect(profile.memberSince, equals(DateTime(2026, 9, 1)));
    });

    test('profile roles contains both owner and treasurer', () async {
      final profile = await repo.getProfile(groupId: 'g1');
      expect(profile.roles.contains(GroupRole.owner), isTrue);
      expect(profile.roles.contains(GroupRole.treasurer), isTrue);
      expect(profile.roles.contains(GroupRole.member), isFalse);
    });

    test('profile equality and hashCode', () async {
      final p1 = await repo.getProfile(groupId: 'g1');
      final p2 = await repo.getProfile(groupId: 'g1');
      expect(p1, equals(p2));
      expect(p1.hashCode, equals(p2.hashCode));
    });

    test('rejects a viewer who is not in the group', () async {
      final outsider = MockProfileRepository(
        latency: Duration.zero,
        currentUserId: () => 'u-outsider',
      );
      expect(
        outsider.getProfile(groupId: 'g1'),
        throwsA(isA<GroupAccessException>()),
      );
    });
  });
}
