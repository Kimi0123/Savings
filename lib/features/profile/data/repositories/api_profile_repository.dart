/// API-backed profile repository.
///
/// Mock data; replaced by an API-backed repository later (this IS that replacement).
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

/// Implements [ProfileRepository] backed by GET /v1/profile.
///
/// Finds the group matching [groupId] in the response's `groups[]`.
/// If the group is not found, throws [GroupAccessException].
///
/// Money fields must be JSON integers — doubles or strings are rejected.
/// Missing required keys throw [ApiException(code: 'invalid_response')].
///
/// Never logs tokens, passwords, emails, IDs or invitation codes.
class ApiProfileRepository implements ProfileRepository {
  final ApiClient _client;

  /// Creates an [ApiProfileRepository].
  ApiProfileRepository({required this._client});

  @override
  Future<UserProfile> getProfile({required String groupId}) async {
    final Map<String, dynamic> body;
    try {
      body = await _client.get('/profile');
    } on ApiException {
      rethrow;
    }

    return _map(body, groupId);
  }

  // ── Mapping ───────────────────────────────────────────────────────────────

  UserProfile _map(Map<String, dynamic> body, String groupId) {
    final user = _requireMap(body, 'user');
    final name = _requireString(user, 'name');

    final rawGroups = body['groups'];
    if (rawGroups is! List) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    // Find the group matching groupId.
    Map<String, dynamic>? groupEntry;
    for (final item in rawGroups) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['id'];
      if (id is String && id == groupId) {
        groupEntry = item;
        break;
      }
    }
    if (groupEntry == null) throw const GroupAccessException();

    final groupName = _requireString(groupEntry, 'name');
    final role = _requireString(groupEntry, 'role');
    final isTreasurer = _requireBool(groupEntry, 'isTreasurer');

    // Money: must be a JSON integer — reject doubles, strings, negative, or out-of-range.
    final rawPaisa = groupEntry['monthlyContributionPaisa'];
    if (rawPaisa is! int || rawPaisa < 0 || rawPaisa > 1000000000) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final dueDay = _requireInt(groupEntry, 'dueDay');
    if (dueDay < 1 || dueDay > 31) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final memberCount = _requireInt(groupEntry, 'memberCount');
    if (memberCount < 0) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final joinedAt = _requireString(groupEntry, 'joinedAt');
    final parsedJoinedAt = DateTime.tryParse(joinedAt);
    if (parsedJoinedAt == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final roles = <GroupRole>{};
    if (role == 'owner') roles.add(GroupRole.owner);
    if (isTreasurer) roles.add(GroupRole.treasurer);
    if (roles.isEmpty) roles.add(GroupRole.member);

    return UserProfile(
      name: name,
      roles: Set<GroupRole>.unmodifiable(roles),
      groupName: groupName,
      monthlyContribution: Money.paisa(rawPaisa),
      dueDay: dueDay,
      memberCount: memberCount,
      memberSince: parsedJoinedAt.toUtc(),
    );
  }

  // ── Strict field accessors ────────────────────────────────────────────────

  static Map<String, dynamic> _requireMap(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is! Map<String, dynamic>) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }

  static String _requireString(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }

  static bool _requireBool(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is! bool) {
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
