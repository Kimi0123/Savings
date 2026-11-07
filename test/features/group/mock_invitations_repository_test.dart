import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/group/domain/entities/invitation.dart';
import 'package:broke_travelers/features/group/domain/repositories/invitations_repository.dart';

void main() {
  var clock = DateTime(2026, 11, 10);
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'demo@example.com',
    groupId: 'g1',
  );
  const joiner = AuthUser(id: 'u-join', name: 'Asha', email: 'a@example.com');

  MockInvitationsRepository repo(
    MockGroupStore store,
    AuthUser? Function() user, {
    String Function()? generator,
  }) => MockInvitationsRepository(
    store: store,
    currentUser: user,
    now: () => clock,
    codeGenerator: generator,
    latency: Duration.zero,
  );

  setUp(() => clock = DateTime(2026, 11, 10));

  test(
    'owner creates invitations newest first with seven day expiry',
    () async {
      final store = MockGroupStore();
      final values = ['ABCD2345', 'EFGH2345'].iterator;
      final invitations = repo(
        store,
        () => owner,
        generator: () {
          values.moveNext();
          return values.current;
        },
      );
      await invitations.createInvitation(groupId: 'g1');
      clock = clock.add(const Duration(minutes: 1));
      final second = await invitations.createInvitation(groupId: 'g1');
      final list = await invitations.getInvitations(groupId: 'g1');
      expect(second.expiresAt, clock.add(const Duration(days: 7)));
      expect(list.first.code, second.code);
    },
  );

  test(
    'revoke and expired invitations are indistinguishable from unknown codes',
    () async {
      final store = MockGroupStore();
      final ownerRepo = repo(store, () => owner);
      await ownerRepo.revokeInvitation(groupId: 'g1', invitationId: 'i1');
      final joinRepo = repo(store, () => joiner);
      Future<InvitationErrorCode> codeFor(String code) async {
        try {
          await joinRepo.acceptInvitation(code: code);
        } on InvitationException catch (error) {
          return error.code;
        }
        throw StateError('expected invitation exception');
      }

      expect(await codeFor('HIMA2345'), InvitationErrorCode.invalidCode);
      expect(await codeFor('ZZZZ2345'), InvitationErrorCode.invalidCode);
    },
  );

  test(
    'accept adds member, consumes code, and grows dashboard target',
    () async {
      final store = MockGroupStore();
      final accepted = await repo(
        store,
        () => joiner,
      ).acceptInvitation(code: 'hima-2345');
      expect(accepted.memberCount, 5);
      expect(store.groups['g1']!.roster.last.userId, 'u-join');
      expect(store.invitations.single.status, MockInvitationStatus.accepted);
      final dashboard = await MockDashboardRepository(
        groups: store.groups,
        latency: Duration.zero,
      ).getDashboardSummary(groupId: 'g1');
      expect(dashboard.monthlyTarget.formatted, 'NPR 3,500');
    },
  );

  test('already grouped and lockout users receive coded errors', () async {
    final store = MockGroupStore();
    final ownerRepo = repo(store, () => owner);
    await expectLater(
      ownerRepo.acceptInvitation(code: 'HIMA2345'),
      throwsA(isA<InvitationException>()),
    );
    final joinRepo = repo(store, () => joiner);
    for (var i = 0; i < 5; i++) {
      await expectLater(
        joinRepo.acceptInvitation(code: 'ZZZZ2345'),
        throwsA(isA<InvitationException>()),
      );
    }
    await expectLater(
      joinRepo.acceptInvitation(code: 'HIMA2345'),
      throwsA(isA<InvitationException>()),
    );
    clock = clock.add(const Duration(minutes: 6));
    expect(await joinRepo.acceptInvitation(code: 'HIMA2345'), isA<Object>());
  });

  test('string forms do not disclose invitation credentials', () {
    final invitation = Invitation(
      id: 'i',
      groupId: 'g1',
      code: 'HIMA2345',
      status: InvitationStatus.pending,
      createdAt: DateTime(2026),
      expiresAt: DateTime(2027),
    );
    expect(invitation.toString(), isNot(contains('HIMA2345')));
    expect(
      const InvitationException(InvitationErrorCode.invalidCode).toString(),
      isNot(contains('HIMA2345')),
    );
    expect(
      const PermissionDeniedException().toString(),
      isNot(contains('HIMA2345')),
    );
  });
}
