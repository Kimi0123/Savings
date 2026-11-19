/// Shared contract tests for ProfileRepository implementations.
///
/// These tests run against both MockProfileRepository and ApiProfileRepository
/// (the latter backed by a MockClient with fixture data).
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/features/profile/data/repositories/api_profile_repository.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/domain/repositories/profile_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';

// ── Fixture data (must match kMock* values) ──────────────────────────────────

const _kGroupId = 'g1';
const _kGroupName = 'Himalayan Crew';
const _kExpectedPaisa = 70000; // 700 NPR
const _kDueDay = 5;
const _kMemberCount = 4;
const _kJoinedAt = '2026-09-01T00:00:00.000Z';
const _kUserName = 'Nirvan';

Map<String, dynamic> _fixtureBody({
  String role = 'owner',
  bool isTreasurer = true,
  int memberCount = _kMemberCount,
  String? groupId,
  int? monthlyContributionPaisa,
  dynamic monthlyContributionPaisaRaw,
  int? dueDay,
  String? joinedAt,
}) {
  final gid = groupId ?? _kGroupId;
  final paisa =
      monthlyContributionPaisaRaw ??
      monthlyContributionPaisa ??
      _kExpectedPaisa;
  return {
    'user': {'id': 'u-demo', 'name': _kUserName, 'email': 'nirvan@example.com'},
    'groups': [
      {
        'id': gid,
        'name': _kGroupName,
        'role': role,
        'isTreasurer': isTreasurer,
        'monthlyContributionPaisa': paisa,
        'dueDay': dueDay ?? _kDueDay,
        'memberCount': memberCount,
        'joinedAt': joinedAt ?? _kJoinedAt,
      },
    ],
  };
}

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiProfileRepository _makeApiRepo(Map<String, dynamic> responseBody) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(
      (_) async => http.Response(
        jsonEncode(responseBody),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
  );
  return ApiProfileRepository(client: client);
}

ApiProfileRepository _makeApiRepoError(String code, {int status = 400}) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {'code': code, 'message': 'server msg'},
        }),
        status,
        headers: {'content-type': 'application/json'},
      ),
    ),
  );
  return ApiProfileRepository(client: client);
}

/// Runs contract assertions shared by all [ProfileRepository] implementations.
void profileRepositoryContract(
  String label,
  ProfileRepository Function() makeRepo,
) {
  group('$label — contract', () {
    test('returns UserProfile with correct name', () async {
      final profile = await makeRepo().getProfile(groupId: _kGroupId);
      expect(profile.name, equals(_kUserName));
    });

    test('returns UserProfile with correct groupName', () async {
      final profile = await makeRepo().getProfile(groupId: _kGroupId);
      expect(profile.groupName, equals(_kGroupName));
    });

    test('returns monthlyContribution as Money.paisa(70000)', () async {
      final profile = await makeRepo().getProfile(groupId: _kGroupId);
      expect(
        profile.monthlyContribution,
        equals(const Money.paisa(_kExpectedPaisa)),
      );
    });

    test('returns dueDay = 5', () async {
      final profile = await makeRepo().getProfile(groupId: _kGroupId);
      expect(profile.dueDay, equals(_kDueDay));
    });

    test('roles contain owner for owner role', () async {
      final profile = await makeRepo().getProfile(groupId: _kGroupId);
      expect(profile.roles.contains(GroupRole.owner), isTrue);
    });

    test('roles contain treasurer for isTreasurer=true', () async {
      final profile = await makeRepo().getProfile(groupId: _kGroupId);
      expect(profile.roles.contains(GroupRole.treasurer), isTrue);
    });

    test('throws GroupAccessException for unknown groupId', () {
      expect(
        makeRepo().getProfile(groupId: 'nonexistent-group'),
        throwsA(isA<GroupAccessException>()),
      );
    });
  });
}

void main() {
  group('MockProfileRepository', () {
    // Run the shared contract against the mock.
    profileRepositoryContract(
      'Mock',
      () => MockProfileRepository(latency: Duration.zero),
    );
  });

  group('ApiProfileRepository', () {
    // Run the shared contract against the API implementation with fixture data.
    profileRepositoryContract('API', () => _makeApiRepo(_fixtureBody()));

    // ── Additional API-specific tests ───────────────────────────────────────

    test(
      'maps member role (not owner, not treasurer) to GroupRole.member',
      () async {
        final repo = _makeApiRepo(
          _fixtureBody(role: 'member', isTreasurer: false),
        );
        final profile = await repo.getProfile(groupId: _kGroupId);
        expect(profile.roles, equals({GroupRole.member}));
      },
    );

    test('maps non-owner treasurer to owner=false, treasurer=true', () async {
      final repo = _makeApiRepo(
        _fixtureBody(role: 'member', isTreasurer: true),
      );
      final profile = await repo.getProfile(groupId: _kGroupId);
      expect(profile.roles.contains(GroupRole.owner), isFalse);
      expect(profile.roles.contains(GroupRole.treasurer), isTrue);
    });

    test('parses memberSince as UTC DateTime', () async {
      final repo = _makeApiRepo(_fixtureBody());
      final profile = await repo.getProfile(groupId: _kGroupId);
      expect(profile.memberSince.isUtc, isTrue);
      expect(profile.memberSince.year, equals(2026));
      expect(profile.memberSince.month, equals(9));
      expect(profile.memberSince.day, equals(1));
    });

    test('throws GroupAccessException when groupId not in groups[]', () {
      final repo = _makeApiRepo(_fixtureBody(groupId: 'other-group-id'));
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('throws GroupAccessException when groups[] is empty', () {
      final repo = _makeApiRepo({
        'user': {'id': 'u', 'name': 'U', 'email': 'u@e.com'},
        'groups': <dynamic>[],
      });
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(isA<GroupAccessException>()),
      );
    });

    // ── Strict DTO validation — money field ──────────────────────────────────

    test('rejects double monthlyContributionPaisa as invalid_response', () {
      final repo = _makeApiRepo(
        _fixtureBody(monthlyContributionPaisaRaw: 700.0),
      );
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects string monthlyContributionPaisa as invalid_response', () {
      final repo = _makeApiRepo(
        _fixtureBody(monthlyContributionPaisaRaw: '70000'),
      );
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects negative monthlyContributionPaisa as invalid_response', () {
      final repo = _makeApiRepo(_fixtureBody(monthlyContributionPaisa: -100));
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects negative memberCount as invalid_response', () {
      final repo = _makeApiRepo(_fixtureBody(memberCount: -1));
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects dueDay 0 as invalid_response', () {
      final repo = _makeApiRepo(_fixtureBody(dueDay: 0));
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects dueDay 32 as invalid_response', () {
      final repo = _makeApiRepo(_fixtureBody(dueDay: 32));
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects malformed joinedAt date as invalid_response', () {
      final repo = _makeApiRepo(_fixtureBody(joinedAt: 'not-a-valid-date'));
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects missing user field as invalid_response', () {
      final repo = _makeApiRepo({
        'groups': [
          {
            'id': _kGroupId,
            'name': _kGroupName,
            'role': 'owner',
            'isTreasurer': true,
            'monthlyContributionPaisa': _kExpectedPaisa,
            'dueDay': _kDueDay,
            'memberCount': _kMemberCount,
            'joinedAt': _kJoinedAt,
          },
        ],
      });
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects missing groups field as ApiException', () {
      final repo = _makeApiRepo({
        'user': {'id': 'u', 'name': 'U', 'email': 'u@e.com'},
      });
      expect(repo.getProfile(groupId: _kGroupId), throwsA(isA<ApiException>()));
    });

    test('rejects missing name in user object as invalid_response', () {
      final repo = _makeApiRepo({
        'user': {'id': 'u', 'email': 'u@e.com'},
        'groups': [
          {
            'id': _kGroupId,
            'name': _kGroupName,
            'role': 'owner',
            'isTreasurer': true,
            'monthlyContributionPaisa': _kExpectedPaisa,
            'dueDay': _kDueDay,
            'memberCount': _kMemberCount,
            'joinedAt': _kJoinedAt,
          },
        ],
      });
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    // ── Parity: monthlyContributionPaisa matches mock ───────────────────────

    test(
      'API and Mock return same monthlyContribution for seeded group',
      () async {
        final apiProfile = await _makeApiRepo(
          _fixtureBody(),
        ).getProfile(groupId: _kGroupId);
        final mockProfile = await MockProfileRepository(
          latency: Duration.zero,
        ).getProfile(groupId: _kGroupId);
        expect(
          apiProfile.monthlyContribution,
          equals(mockProfile.monthlyContribution),
        );
      },
    );

    test('API and Mock return same dueDay for seeded group', () async {
      final apiProfile = await _makeApiRepo(
        _fixtureBody(),
      ).getProfile(groupId: _kGroupId);
      final mockProfile = await MockProfileRepository(
        latency: Duration.zero,
      ).getProfile(groupId: _kGroupId);
      expect(apiProfile.dueDay, equals(mockProfile.dueDay));
    });

    // ── API error propagation ────────────────────────────────────────────────

    test('propagates group_not_found as ApiException', () {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        repo.getProfile(groupId: _kGroupId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'group_not_found'),
        ),
      );
    });
  });
}
