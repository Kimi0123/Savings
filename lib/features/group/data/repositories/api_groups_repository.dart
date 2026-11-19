/// API-backed implementation of [GroupsRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';

/// Implementation of [GroupsRepository] that communicates with the REST API.
class ApiGroupsRepository implements GroupsRepository {
  final ApiClient _client;

  /// Creates an [ApiGroupsRepository] using [_client].
  const ApiGroupsRepository({required this._client});

  @override
  Future<Group> getGroup({required String groupId}) async {
    try {
      final res = await _client.get('/groups/$groupId');
      return mapGroup(res);
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.post(
        '/groups',
        body: {
          'name': name,
          'monthlyContributionPaisa': monthlyContribution.paisa,
          'dueDay': dueDay,
        },
        idempotencyKey: idempotencyKey,
      );
      return mapGroup(res);
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) async {
    try {
      final res = await _client.patch(
        '/groups/$groupId/settings',
        body: {'name': name, 'dueDay': dueDay},
      );
      return mapGroup(res);
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  /// Maps a raw JSON object to a [Group] entity.
  ///
  /// Throws [ApiException] with code `invalid_response` if any field is missing,
  /// malformed, out of range, or of an unexpected type.
  static Group mapGroup(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final name = _requireString(json, 'name');

    final rawPaisa = json['monthlyContributionPaisa'];
    if (rawPaisa is! int || rawPaisa < 0 || rawPaisa > 1000000000) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final dueDay = _requireInt(json, 'dueDay');
    if (dueDay < 1 || dueDay > 31) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final memberCount = _requireInt(json, 'memberCount');
    if (memberCount < 0) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final createdAt = _requireString(json, 'createdAt');
    final parsedCreatedAt = DateTime.tryParse(createdAt);
    if (parsedCreatedAt == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    return Group(
      id: id,
      name: name,
      monthlyContribution: Money.paisa(rawPaisa),
      dueDay: dueDay,
      createdAt: parsedCreatedAt.toUtc(),
      memberCount: memberCount,
    );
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

  static int _requireInt(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is! int) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }
}
