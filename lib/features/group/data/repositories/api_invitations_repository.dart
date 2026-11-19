/// API-backed implementation of [InvitationsRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/invitation_code.dart';
import '../../domain/repositories/invitations_repository.dart';
import 'api_groups_repository.dart';

/// Implementation of [InvitationsRepository] that communicates with the REST API.
class ApiInvitationsRepository implements InvitationsRepository {
  final ApiClient _client;

  /// Creates an [ApiInvitationsRepository] using [_client].
  const ApiInvitationsRepository({required this._client});

  @override
  Future<List<Invitation>> getInvitations({required String groupId}) async {
    try {
      final res = await _client.getList('/groups/$groupId/invitations');
      final list = <Invitation>[];
      for (final item in res) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        list.add(_mapInvitation(item, groupId: groupId));
      }
      return List<Invitation>.unmodifiable(list);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<Invitation> createInvitation({
    required String groupId,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.post(
        '/groups/$groupId/invitations',
        idempotencyKey: idempotencyKey,
      );
      return _mapInvitation(res, groupId: groupId);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> revokeInvitation({
    required String groupId,
    required String invitationId,
  }) async {
    try {
      await _client.delete('/groups/$groupId/invitations/$invitationId');
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<Group> acceptInvitation({
    required String code,
    String? idempotencyKey,
  }) async {
    try {
      final normalized = normalizeInvitationCode(code);
      final res = await _client.post(
        '/invitations/accept',
        body: {'code': normalized},
        idempotencyKey: idempotencyKey,
      );
      final groupJson = res['group'];
      if (groupJson is! Map<String, dynamic>) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      return ApiGroupsRepository.mapGroup(groupJson);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  Exception _mapException(ApiException e) {
    return switch (e.code) {
      'invalid_invitation_code' => const InvitationException(
        InvitationErrorCode.invalidCode,
      ),
      'already_in_group' => const InvitationException(
        InvitationErrorCode.alreadyInGroup,
      ),
      'too_many_attempts' => const InvitationException(
        InvitationErrorCode.tooManyAttempts,
      ),
      _ => ApiErrorMapper.map(e),
    };
  }

  static Invitation _mapInvitation(
    Map<String, dynamic> json, {
    required String groupId,
  }) {
    final id = _requireString(json, 'id');
    final code = _requireString(json, 'code');
    final statusString = _requireString(json, 'status');
    final status = _parseInvitationStatus(statusString);

    final createdAtStr = _requireString(json, 'createdAt');
    final createdAt = DateTime.tryParse(createdAtStr);
    if (createdAt == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final expiresAtStr = _requireString(json, 'expiresAt');
    final expiresAt = DateTime.tryParse(expiresAtStr);
    if (expiresAt == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    return Invitation(
      id: id,
      groupId: groupId,
      code: code,
      status: status,
      createdAt: createdAt.toUtc(),
      expiresAt: expiresAt.toUtc(),
    );
  }

  static InvitationStatus _parseInvitationStatus(String value) {
    return switch (value) {
      'pending' => InvitationStatus.pending,
      'accepted' => InvitationStatus.accepted,
      'revoked' => InvitationStatus.revoked,
      'expired' => InvitationStatus.expired,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
  }

  static String _requireString(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is! String || v.isEmpty) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }
}
