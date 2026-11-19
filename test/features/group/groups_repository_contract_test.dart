/// Contract and mapping tests for [GroupsRepository] implementations.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/group_creation_exception.dart';
import 'package:broke_travelers/core/error/group_validation_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/group/data/repositories/api_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

Map<String, dynamic> _groupJson({
  String id = 'g1',
  String name = 'Himalayan Crew',
  int monthlyContributionPaisa = 70000,
  int dueDay = 5,
  int memberCount = 4,
  String createdAt = '2026-09-01T00:00:00.000Z',
}) {
  return {
    'id': id,
    'name': name,
    'monthlyContributionPaisa': monthlyContributionPaisa,
    'dueDay': dueDay,
    'memberCount': memberCount,
    'createdAt': createdAt,
  };
}

ApiGroupsRepository _makeApiRepo(
  Map<String, dynamic> Function(http.Request request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient((request) async {
      final body = handler(request);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  return ApiGroupsRepository(client: client);
}

ApiGroupsRepository _makeApiRepoError(String code, {int status = 400}) {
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
  return ApiGroupsRepository(client: client);
}

void main() {
  group('GroupsRepository — getGroup (Mock)', () {
    test('returns expected attributes', () async {
      // u-demo is the owner of seed g1
      final store = MockGroupStore();
      final repo = MockGroupsRepository(
        store: store,
        currentUser: () => const AuthUser(
          id: 'u-demo',
          name: 'Nirvan',
          email: 'nirvan@example.com',
        ),
      );
      final group = await repo.getGroup(groupId: 'g1');
      expect(group.id, equals('g1'));
      expect(group.name, equals('Himalayan Crew'));
      expect(group.monthlyContribution, equals(const Money.paisa(70000)));
      expect(group.dueDay, equals(5));
      expect(group.memberCount, equals(4));
    });

    test('unknown id throws GroupAccessException', () async {
      final store = MockGroupStore();
      final repo = MockGroupsRepository(store: store);
      expect(
        () => repo.getGroup(groupId: 'unknown-group'),
        throwsA(isA<GroupAccessException>()),
      );
    });
  });

  group('GroupsRepository — getGroup (API)', () {
    test('returns expected attributes', () async {
      final repo = _makeApiRepo((_) => _groupJson());
      final group = await repo.getGroup(groupId: 'g1');
      expect(group.id, equals('g1'));
      expect(group.name, equals('Himalayan Crew'));
      expect(group.monthlyContribution, equals(const Money.paisa(70000)));
      expect(group.dueDay, equals(5));
      expect(group.memberCount, equals(4));
    });
  });

  group('GroupsRepository — createGroup (Mock)', () {
    test('creates group and returns it (user has no existing group)', () async {
      // fresh store, no memberships — user can create
      final store = MockGroupStore(
        groups: {},
        membershipByUserId: {},
        invitations: [],
      );
      final repo = MockGroupsRepository(
        store: store,
        currentUser: () => const AuthUser(
          id: 'u-new',
          name: 'New User',
          email: 'new@example.com',
        ),
      );
      final group = await repo.createGroup(
        name: 'Adventure Fund',
        monthlyContribution: const Money.paisa(50000),
        dueDay: 10,
      );
      expect(group.name, equals('Adventure Fund'));
      expect(group.monthlyContribution, equals(const Money.paisa(50000)));
      expect(group.dueDay, equals(10));
      expect(group.memberCount, equals(1));
    });
  });

  group('GroupsRepository — createGroup (API)', () {
    test('creates group and returns it', () async {
      final repo = _makeApiRepo((request) {
        final parsed = jsonDecode(request.body) as Map<String, dynamic>;
        return _groupJson(
          name: parsed['name'] as String,
          monthlyContributionPaisa: parsed['monthlyContributionPaisa'] as int,
          dueDay: parsed['dueDay'] as int,
          memberCount: 1,
        );
      });
      final group = await repo.createGroup(
        name: 'New Adventure',
        monthlyContribution: const Money.paisa(50000),
        dueDay: 10,
      );
      expect(group.name, equals('New Adventure'));
      expect(group.monthlyContribution, equals(const Money.paisa(50000)));
      expect(group.dueDay, equals(10));
      expect(group.memberCount, equals(1));
    });
  });

  group('GroupsRepository — updateGroupSettings (Mock)', () {
    test('owner can update name and dueDay', () async {
      // u-demo is owner of seed g1
      final store = MockGroupStore();
      final repo = MockGroupsRepository(
        store: store,
        currentUser: () => const AuthUser(
          id: 'u-demo',
          name: 'Nirvan',
          email: 'nirvan@example.com',
        ),
      );
      final updated = await repo.updateGroupSettings(
        groupId: 'g1',
        name: 'Updated Crew',
        dueDay: 15,
      );
      expect(updated.name, equals('Updated Crew'));
      expect(updated.dueDay, equals(15));
    });
  });

  group('GroupsRepository — updateGroupSettings (API)', () {
    test('updates name and dueDay', () async {
      final repo = _makeApiRepo((request) {
        final parsed = jsonDecode(request.body) as Map<String, dynamic>;
        return _groupJson(
          name: parsed['name'] as String,
          dueDay: parsed['dueDay'] as int,
        );
      });
      final updated = await repo.updateGroupSettings(
        groupId: 'g1',
        name: 'Updated Crew',
        dueDay: 15,
      );
      expect(updated.name, equals('Updated Crew'));
      expect(updated.dueDay, equals(15));
    });
  });

  group('ApiGroupsRepository Error Mappings', () {
    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getGroup(groupId: 'g-missing'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('forbidden maps to PermissionDeniedException', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.updateGroupSettings(groupId: 'g1', name: 'X', dueDay: 1),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('invalid_group_settings maps to GroupValidationException', () async {
      final repo = _makeApiRepoError('invalid_group_settings', status: 400);
      expect(
        () => repo.updateGroupSettings(groupId: 'g1', name: '', dueDay: 99),
        throwsA(isA<GroupValidationException>()),
      );
    });

    test('group_creation_failed maps to GroupCreationException', () async {
      final repo = _makeApiRepoError('group_creation_failed', status: 400);
      expect(
        () => repo.createGroup(
          name: 'Fail',
          monthlyContribution: const Money.paisa(1000),
          dueDay: 1,
        ),
        throwsA(isA<GroupCreationException>()),
      );
    });

    test('unmapped code (email_not_verified) remains ApiException', () async {
      final repo = _makeApiRepoError('email_not_verified', status: 403);
      expect(
        () => repo.createGroup(
          name: 'Fail',
          monthlyContribution: const Money.paisa(1000),
          dueDay: 1,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'email_not_verified',
          ),
        ),
      );
    });
  });

  group('ApiGroupsRepository DTO Parsing', () {
    test('missing id throws invalid_response', () {
      final json = _groupJson()..remove('id');
      expect(
        () => ApiGroupsRepository.mapGroup(json),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('empty name throws invalid_response', () {
      final json = _groupJson(name: '');
      expect(
        () => ApiGroupsRepository.mapGroup(json),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('negative monthlyContributionPaisa throws invalid_response', () {
      final json = _groupJson(monthlyContributionPaisa: -100);
      expect(
        () => ApiGroupsRepository.mapGroup(json),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('dueDay outside 1..31 throws invalid_response', () {
      final json = _groupJson(dueDay: 32);
      expect(
        () => ApiGroupsRepository.mapGroup(json),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('negative memberCount throws invalid_response', () {
      final json = _groupJson(memberCount: -1);
      expect(
        () => ApiGroupsRepository.mapGroup(json),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('malformed createdAt throws invalid_response', () {
      final json = _groupJson(createdAt: 'not-a-date');
      expect(
        () => ApiGroupsRepository.mapGroup(json),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });
}
