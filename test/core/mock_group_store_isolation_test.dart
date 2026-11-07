import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';

void main() {
  test(
    'stores deep-copy defaults and isolate roster and invitation mutation',
    () async {
      final storeA = MockGroupStore();
      final storeB = MockGroupStore();
      const joiner = AuthUser(
        id: 'u-isolated',
        name: 'Isla',
        email: 'i@example.com',
      );
      final invitations = MockInvitationsRepository(
        store: storeA,
        currentUser: () => joiner,
        now: () => DateTime(2026, 11, 10),
        latency: Duration.zero,
      );

      await invitations.acceptInvitation(code: 'HIMA2345');

      expect(storeA.groups['g1']!.roster, hasLength(5));
      expect(storeB.groups['g1']!.roster, hasLength(4));
      expect(MockGroupStore().groups['g1']!.roster, hasLength(4));
      expect(kMockGroups['g1']!.roster, hasLength(4));
      expect(
        () => kMockGroups['g1']!.roster.add(kMockGroups['g1']!.roster.first),
        throwsUnsupportedError,
      );
      expect(storeA.invitations.single.status, MockInvitationStatus.accepted);
      expect(storeB.invitations.single.status, MockInvitationStatus.pending);
    },
  );
}
