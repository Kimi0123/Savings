import 'dart:math';

import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/invitation_code.dart';
import '../../domain/repositories/invitations_repository.dart';

/// Mock data; replaced by an API-backed repository later.
class MockInvitationsRepository implements InvitationsRepository {
  final MockGroupStore store;
  final AuthUser? Function() currentUser;
  final DateTime Function() now;
  final String Function()? codeGenerator;
  final Duration latency;
  final Duration lockoutDuration;
  final int maxFailedAttempts;
  final Map<String, List<DateTime>> _failedAttempts = {};
  int _counter = 0;

  MockInvitationsRepository({
    required this.store,
    required this.currentUser,
    required this.now,
    this.codeGenerator,
    this.latency = const Duration(milliseconds: 400),
    this.lockoutDuration = const Duration(minutes: 5),
    this.maxFailedAttempts = 5,
  });

  Future<void> _delay() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  AuthUser _requireOwner(String groupId) {
    final user = currentUser();
    final group = store.groups[groupId];
    if (user == null || group == null) {
      throw const GroupAccessException();
    }
    final member = group.activeRoster
        .where((m) => m.userId == user.id)
        .firstOrNull;
    if (member == null) {
      throw const GroupAccessException();
    }
    if (!member.roles.contains(GroupRole.owner)) {
      throw const PermissionDeniedException();
    }
    return user;
  }

  InvitationStatus _status(MockInvitation invitation) {
    if (invitation.status == MockInvitationStatus.accepted) {
      return InvitationStatus.accepted;
    }
    if (invitation.status == MockInvitationStatus.revoked) {
      return InvitationStatus.revoked;
    }
    if (!invitation.expiresAt.isAfter(now())) {
      return InvitationStatus.expired;
    }
    return InvitationStatus.pending;
  }

  Invitation _toDomain(MockInvitation invitation) => Invitation(
    id: invitation.id,
    groupId: invitation.groupId,
    code: invitation.code,
    status: _status(invitation),
    createdAt: invitation.createdAt,
    expiresAt: invitation.expiresAt,
  );

  @override
  Future<List<Invitation>> getInvitations({required String groupId}) async {
    await _delay();
    _requireOwner(groupId);
    final result = store.invitations
        .where((item) => item.groupId == groupId)
        .map(_toDomain)
        .toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  String _generateCode() {
    final generator = codeGenerator;
    if (generator != null) {
      return normalizeInvitationCode(generator());
    }
    final random = Random.secure();
    return List.generate(
      invitationCodeLength,
      (_) =>
          invitationCodeAlphabet[random.nextInt(invitationCodeAlphabet.length)],
    ).join();
  }

  @override
  Future<Invitation> createInvitation({
    required String groupId,
    String? idempotencyKey,
  }) async {
    await _delay();
    _requireOwner(groupId);
    String code;
    do {
      code = _generateCode();
    } while (store.invitations.any((item) => item.code == code));
    _counter++;
    final invitation = MockInvitation(
      id: 'i-${store.invitations.length + _counter}',
      groupId: groupId,
      code: code,
      status: MockInvitationStatus.pending,
      createdAt: now(),
      expiresAt: now().add(const Duration(days: 7)),
    );
    store.invitations.add(invitation);
    return _toDomain(invitation);
  }

  @override
  Future<void> revokeInvitation({
    required String groupId,
    required String invitationId,
  }) async {
    await _delay();
    _requireOwner(groupId);
    final matches = store.invitations
        .where((item) => item.id == invitationId && item.groupId == groupId)
        .toList();
    if (matches.isEmpty) {
      throw const GroupAccessException();
    }
    final invitation = matches.single;
    if (invitation.status == MockInvitationStatus.pending) {
      invitation.status = MockInvitationStatus.revoked;
    }
  }

  bool _lockedOut(String userId) {
    final cutoff = now().subtract(lockoutDuration);
    final attempts = _failedAttempts.putIfAbsent(userId, () => [])
      ..removeWhere((time) => time.isBefore(cutoff));
    return attempts.length >= maxFailedAttempts;
  }

  Group _group(MockInvitation invitation) {
    final data = store.groups[invitation.groupId]!;
    return Group(
      id: data.id,
      name: data.name,
      monthlyContribution: Money.paisa(data.expectedPaisa),
      dueDay: data.dueDay,
      createdAt: data.createdAt,
      memberCount: data.activeRoster.length,
    );
  }

  @override
  Future<Group> acceptInvitation({
    required String code,
    String? idempotencyKey,
  }) async {
    await _delay();
    final user = currentUser();
    if (user == null) {
      throw const GroupAccessException();
    }
    if (store.membershipByUserId.containsKey(user.id)) {
      throw const InvitationException(InvitationErrorCode.alreadyInGroup);
    }
    if (_lockedOut(user.id)) {
      throw const InvitationException(InvitationErrorCode.tooManyAttempts);
    }
    final normalized = normalizeInvitationCode(code);
    final matches = store.invitations
        .where(
          (item) =>
              item.code == normalized &&
              _status(item) == InvitationStatus.pending,
        )
        .toList();
    if (matches.isEmpty) {
      _failedAttempts.putIfAbsent(user.id, () => []).add(now());
      throw const InvitationException(InvitationErrorCode.invalidCode);
    }
    final invitation = matches.single;
    final data = store.groups[invitation.groupId]!;
    data.roster.add(
      MockRosterMember(
        id: 'm-${data.id}-${data.roster.length + 1}',
        name: user.name,
        roles: const {GroupRole.member},
        joinedAt: now(),
        expectedPaisa: data.expectedPaisa,
        userId: user.id,
      ),
    );
    store.membershipByUserId[user.id] = data.id;
    invitation.status = MockInvitationStatus.accepted;
    _failedAttempts.remove(user.id);
    return _group(invitation);
  }
}
