/// API-backed implementation of [MembersRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/member_detail.dart';
import '../../domain/repositories/members_repository.dart';

/// Implementation of [MembersRepository] that communicates with the REST API.
class ApiMembersRepository implements MembersRepository {
  final ApiClient _client;

  /// Creates an [ApiMembersRepository] using [_client].
  const ApiMembersRepository({required this._client});

  @override
  Future<List<GroupMember>> getMembers({required String groupId}) async {
    try {
      final res = await _client.getList('/groups/$groupId/members');
      final list = <GroupMember>[];
      for (final item in res) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        list.add(_mapMember(item));
      }
      return List<GroupMember>.unmodifiable(list);
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<MemberDetail?> getMemberDetail({
    required String groupId,
    required String memberId,
  }) async {
    try {
      final res = await _client.get('/groups/$groupId/members/$memberId');
      return _mapMemberDetail(res);
    } on ApiException catch (e) {
      if (e.code == 'member_not_found') {
        return null;
      }
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<void> setTreasurerRole({
    required String groupId,
    required String memberId,
    required bool isTreasurer,
  }) async {
    try {
      await _client.patch(
        '/groups/$groupId/members/$memberId/role',
        body: {'isTreasurer': isTreasurer},
      );
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<void> removeMember({
    required String groupId,
    required String memberId,
  }) async {
    try {
      await _client.delete('/groups/$groupId/members/$memberId');
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  static GroupMember _mapMember(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final displayName = _requireString(json, 'displayName');
    final isCurrentUser = _requireBool(json, 'isCurrentUser');

    final rawRoles = json['roles'];
    if (rawRoles is! List) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    final roles = <GroupRole>{};
    for (final r in rawRoles) {
      if (r is! String) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      roles.add(_parseGroupRole(r));
    }

    final joinedAtStr = _requireString(json, 'joinedAt');
    final joinedAt = DateTime.tryParse(joinedAtStr);
    if (joinedAt == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final statusStr = _requireString(json, 'currentPeriodStatus');
    final currentPeriodStatus = _parsePaymentStatus(statusStr);

    return GroupMember(
      id: id,
      displayName: displayName,
      roles: Set<GroupRole>.unmodifiable(roles),
      joinedAt: joinedAt.toUtc(),
      isCurrentUser: isCurrentUser,
      currentPeriodStatus: currentPeriodStatus,
    );
  }

  static MemberDetail _mapMemberDetail(Map<String, dynamic> json) {
    final memberJson = _requireMap(json, 'member');
    final member = _mapMember(memberJson);

    final verifiedPaisa = _requirePaisa(json, 'verifiedTotalPaisa');
    final pendingPaisa = _requirePaisa(json, 'pendingTotalPaisa');
    final verifiedMonthCount = _requireInt(json, 'verifiedMonthCount');
    if (verifiedMonthCount < 0) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawHistory = json['history'];
    if (rawHistory is! List) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final history = <MemberContributionRecord>[];
    for (final item in rawHistory) {
      if (item is! Map<String, dynamic>) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      history.add(_mapHistoryRecord(item));
    }

    return MemberDetail(
      member: member,
      verifiedTotal: Money.paisa(verifiedPaisa),
      pendingTotal: Money.paisa(pendingPaisa),
      verifiedMonthCount: verifiedMonthCount,
      history: List<MemberContributionRecord>.unmodifiable(history),
    );
  }

  static MemberContributionRecord _mapHistoryRecord(Map<String, dynamic> json) {
    final monthStr = _requireString(json, 'month');
    final month = _parseHistoryMonth(monthStr);

    final expectedPaisa = _requirePaisa(json, 'expectedPaisa');
    final paidPaisa = _requirePaisa(json, 'paidPaisa');

    final statusStr = _requireString(json, 'status');
    final status = _parsePaymentStatus(statusStr);

    DateTime? recordedAt;
    final rawRecordedAt = json['recordedAt'];
    if (rawRecordedAt != null) {
      if (rawRecordedAt is! String) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      final parsed = DateTime.tryParse(rawRecordedAt);
      if (parsed == null) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      recordedAt = parsed.toUtc();
    }

    return MemberContributionRecord(
      month: month,
      expected: Money.paisa(expectedPaisa),
      paid: Money.paisa(paidPaisa),
      status: status,
      recordedAt: recordedAt,
    );
  }

  /// Parses an API instant into Nepal Standard Time (UTC+05:45) and returns
  /// the 1st of that calendar month in the local DateTime convention.
  static DateTime _parseHistoryMonth(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    final utc = parsed.toUtc();
    final npt = utc.add(const Duration(hours: 5, minutes: 45));
    return DateTime(npt.year, npt.month, 1);
  }

  static GroupRole _parseGroupRole(String role) {
    return switch (role) {
      'owner' => GroupRole.owner,
      'treasurer' => GroupRole.treasurer,
      'member' => GroupRole.member,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
  }

  static PaymentStatus _parsePaymentStatus(String status) {
    return switch (status) {
      'notSubmitted' => PaymentStatus.notSubmitted,
      'pendingVerification' => PaymentStatus.pendingVerification,
      'verified' => PaymentStatus.verified,
      'rejected' => PaymentStatus.rejected,
      'overdue' => PaymentStatus.overdue,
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

  static int _requirePaisa(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is! int || v < 0 || v > 1000000000) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }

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
}
