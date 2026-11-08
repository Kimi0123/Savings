import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_validation_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';

void main() {
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  test(
    'owner settings update records a field audit entry per change',
    () async {
      final store = MockGroupStore();
      final repository = MockGroupsRepository(
        store: store,
        currentUser: () => owner,
        now: () => DateTime(2026, 11, 10),
        latency: Duration.zero,
      );
      final updated = await repository.updateGroupSettings(
        groupId: 'g1',
        name: 'Himalayan Crew 2027',
        dueDay: 12,
      );
      expect(updated.name, 'Himalayan Crew 2027');
      expect(updated.dueDay, 12);
      expect(
        store.auditLog.map(
          (entry) =>
              (entry.field, entry.before, entry.after, entry.actorUserId),
        ),
        [
          ('group.name', 'Himalayan Crew', 'Himalayan Crew 2027', 'u-demo'),
          ('group.dueDay', '5', '12', 'u-demo'),
        ],
      );
    },
  );

  test(
    'no-op and invalid settings never alter money or audit history',
    () async {
      final store = MockGroupStore();
      final repository = MockGroupsRepository(
        store: store,
        currentUser: () => owner,
        now: () => DateTime(2026, 11, 10),
        latency: Duration.zero,
      );
      final beforeEntries = List.of(store.groups['g1']!.entries);
      await repository.updateGroupSettings(
        groupId: 'g1',
        name: 'Himalayan Crew',
        dueDay: 5,
      );
      expect(store.auditLog, isEmpty);
      expect(store.groups['g1']!.entries, beforeEntries);
      expect(store.groups['g1']!.expectedPaisa, 70000);
      expect(
        repository.updateGroupSettings(groupId: 'g1', name: '', dueDay: 29),
        throwsA(isA<GroupValidationException>()),
      );
    },
  );
}
