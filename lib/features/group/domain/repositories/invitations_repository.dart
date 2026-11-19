import '../entities/group.dart';
import '../entities/invitation.dart';

abstract interface class InvitationsRepository {
  Future<List<Invitation>> getInvitations({required String groupId});
  Future<Invitation> createInvitation({
    required String groupId,
    String? idempotencyKey,
  });
  Future<void> revokeInvitation({
    required String groupId,
    required String invitationId,
  });
  Future<Group> acceptInvitation({
    required String code,
    String? idempotencyKey,
  });
}

enum InvitationErrorCode { invalidCode, alreadyInGroup, tooManyAttempts }

class InvitationException implements Exception {
  final InvitationErrorCode code;
  const InvitationException(this.code);

  @override
  String toString() => 'InvitationException($code)';
}
