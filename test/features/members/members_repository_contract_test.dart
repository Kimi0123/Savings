/// Contract and mapping tests for [MembersRepository] implementations.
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
import 'package:broke_travelers/core/error/member_removal_blocked_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/members/data/repositories/api_members_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/domain/repositories/members_repository.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

Map<String, dynamic> _memberJson({
  String id = 'm1',
  String displayName = 'Nirvan',
  List<String> roles = const ['owner', 'treasurer'],
  String joinedAt = '2026-09-01T00:00:00.000Z',
  bool isCurrentUser = true,
  String currentPeriodStatus = 'verified',
}) {
  return {
    'id': id,
    'displayName': displayName,
    'roles': roles,
    'joinedAt': joinedAt,
    'isCurrentUser': isCurrentUser,
    'currentPeriodStatus': currentPeriodStatus,
  };
}

Map<String, dynamic> _historyRecordJson({
  // month is UTC instant; this one = November 2026 NPT (UTC+5:45)
  String month = '2026-10-31T18:15:00.000Z',
  int expectedPaisa = 70000,
  int paidPaisa = 70000,
  String status = 'verified',
  String? recordedAt = '2026-11-02T09:00:00.000Z',
}) {
  return {
    'month': month,
    'expectedPaisa': expectedPaisa,
    'paidPaisa': paidPaisa,
    'status': status,
    'recordedAt': recordedAt,
  };
}

Map<String, dynamic> _memberDetailJson({
  Map<String, dynamic>? member,
  int verifiedTotalPaisa = 70000,
  int pendingTotalPaisa = 0,
  int verifiedMonthCount = 1,
  List<Map<String, dynamic>>? history,
}) {
  return {
    'member': member ?? _memberJson(),
    'verifiedTotalPaisa': verifiedTotalPaisa,
    'pendingTotalPaisa': pendingTotalPaisa,
    'verifiedMonthCount': verifiedMonthCount,
    'history': history ?? [_historyRecordJson()],
  };
}

ApiMembersRepository _makeApiRepo(
  http.Response Function(http.Request request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient((req) async => handler(req)),
  );
  return ApiMembersRepository(client: client);
}

ApiMembersRepository _makeApiRepoError(String code, {int status = 400}) {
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
  return ApiMembersRepository(client: client);
}

void main() {
  group('MembersRepository Contract', () {
    final fixtures = <(String, MembersRepository Function())>[
      (
        'Mock',
        () {
          final store = MockGroupStore();
          return MockMembersRepository(
            store: store,
            currentUser: () => const AuthUser(
              id: 'u-demo',
              name: 'Nirvan',
              email: 'nirvan@example.com',
            ),
          );
        },
      ),
      (
        'API',
        () => _makeApiRepo((request) {
          if (request.method == 'GET' &&
              request.url.path.endsWith('/members')) {
            return http.Response(
              jsonEncode([_memberJson()]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'GET' &&
              request.url.path.endsWith('/members/m1')) {
            return http.Response(
              jsonEncode(_memberDetailJson()),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          throw UnimplementedError();
        }),
      ),
    ];

    for (final (name, factory) in fixtures) {
      group('($name)', () {
        test('getMembers returns group members', () async {
          final repo = factory();
          final members = await repo.getMembers(groupId: 'g1');
          expect(members, isNotEmpty);
          expect(members.first.id, equals('m1'));
          expect(members.first.displayName, equals('Nirvan'));
          expect(members.first.roles, contains(GroupRole.owner));
        });

        test('getMemberDetail returns member detail', () async {
          final repo = factory();
          final detail = await repo.getMemberDetail(
            groupId: 'g1',
            memberId: 'm1',
          );
          expect(detail, isNotNull);
          expect(detail!.member.id, equals('m1'));
          expect(detail.member.displayName, equals('Nirvan'));
          expect(detail.verifiedMonthCount, isNonNegative);
        });
      });
    }
  });

  group('ApiMembersRepository — getMembers', () {
    test('returns list with correct attributes', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode([
            _memberJson(),
            _memberJson(
              id: 'm2',
              displayName: 'Sita',
              roles: ['member'],
              isCurrentUser: false,
              currentPeriodStatus: 'notSubmitted',
            ),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final members = await repo.getMembers(groupId: 'g1');
      expect(members.length, equals(2));
      expect(members[0].id, equals('m1'));
      expect(members[0].displayName, equals('Nirvan'));
      expect(
        members[0].roles,
        containsAll([GroupRole.owner, GroupRole.treasurer]),
      );
      expect(members[0].isCurrentUser, isTrue);
      expect(members[0].currentPeriodStatus, equals(PaymentStatus.verified));
      expect(
        members[1].currentPeriodStatus,
        equals(PaymentStatus.notSubmitted),
      );
    });

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getMembers(groupId: 'g-missing'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('unknown role string throws invalid_response', () async {
      final badMember = _memberJson(roles: ['superadmin']);
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode([badMember]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.getMembers(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test(
      'unknown currentPeriodStatus string throws invalid_response',
      () async {
        final badMember = _memberJson(currentPeriodStatus: 'unknown_status');
        final repo = _makeApiRepo(
          (_) => http.Response(
            jsonEncode([badMember]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        expect(
          () => repo.getMembers(groupId: 'g1'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'invalid_response',
            ),
          ),
        );
      },
    );

    test('malformed joinedAt throws invalid_response', () async {
      final badMember = {
        'id': 'm1',
        'displayName': 'X',
        'roles': <String>[],
        'joinedAt': 'not-a-date',
        'isCurrentUser': false,
        'currentPeriodStatus': 'notSubmitted',
      };
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode([badMember]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.getMembers(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  group('ApiMembersRepository — getMemberDetail', () {
    test('returns member detail with correct attributes', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode(_memberDetailJson()),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final detail = await repo.getMemberDetail(groupId: 'g1', memberId: 'm1');
      expect(detail, isNotNull);
      expect(detail!.member.id, equals('m1'));
      expect(detail.verifiedTotal, equals(const Money.paisa(70000)));
      expect(detail.pendingTotal, equals(const Money.zero()));
      expect(detail.verifiedMonthCount, equals(1));
      expect(detail.history.length, equals(1));
    });

    test('member_not_found returns null', () async {
      final repo = _makeApiRepoError('member_not_found', status: 404);
      final result = await repo.getMemberDetail(
        groupId: 'g1',
        memberId: 'm-missing',
      );
      expect(result, isNull);
    });

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getMemberDetail(groupId: 'g-missing', memberId: 'm1'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('history month UTC instant maps to NPT calendar month', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode(
            _memberDetailJson(
              history: [_historyRecordJson(month: '2026-10-31T18:15:00.000Z')],
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final detail = await repo.getMemberDetail(groupId: 'g1', memberId: 'm1');
      expect(detail!.history.first.month, equals(DateTime(2026, 11, 1)));
    });

    test('history month is device-timezone independent', () async {
      for (final raw in [
        '2026-10-31T18:15:00.000Z', // exactly midnight NPT
        '2026-10-31T18:14:59.000Z', // 1s before midnight NPT → October
        '2026-10-31T23:59:59.000Z', // late UTC same day → NPT Nov 1
      ]) {
        final repo = _makeApiRepo(
          (_) => http.Response(
            jsonEncode(
              _memberDetailJson(history: [_historyRecordJson(month: raw)]),
            ),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        final detail = await repo.getMemberDetail(
          groupId: 'g1',
          memberId: 'm1',
        );
        final expectedMonth = raw == '2026-10-31T18:14:59.000Z' ? 10 : 11;
        expect(
          detail!.history.first.month.month,
          equals(expectedMonth),
          reason: 'UTC $raw should map to month $expectedMonth in NPT',
        );
      }
    });

    test('unknown history status string throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode(
            _memberDetailJson(
              history: [_historyRecordJson(status: 'cancelled')],
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.getMemberDetail(groupId: 'g1', memberId: 'm1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('malformed history month throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode(
            _memberDetailJson(
              history: [_historyRecordJson(month: 'not-a-date')],
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.getMemberDetail(groupId: 'g1', memberId: 'm1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('negative verifiedTotalPaisa throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode(_memberDetailJson(verifiedTotalPaisa: -1)),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.getMemberDetail(groupId: 'g1', memberId: 'm1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  group('ApiMembersRepository — setTreasurerRole', () {
    test('succeeds on 200', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode(_memberJson()),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await repo.setTreasurerRole(
        groupId: 'g1',
        memberId: 'm2',
        isTreasurer: true,
      );
    });

    test('forbidden maps to PermissionDeniedException', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.setTreasurerRole(
          groupId: 'g1',
          memberId: 'm2',
          isTreasurer: true,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test(
      'cannot_remove_last_treasurer maps to MemberRemovalBlockedException(lastTreasurer)',
      () async {
        final repo = _makeApiRepoError(
          'cannot_remove_last_treasurer',
          status: 409,
        );
        expect(
          () => repo.setTreasurerRole(
            groupId: 'g1',
            memberId: 'm2',
            isTreasurer: false,
          ),
          throwsA(
            isA<MemberRemovalBlockedException>().having(
              (e) => e.reason,
              'reason',
              MemberRemovalBlockReason.lastTreasurer,
            ),
          ),
        );
      },
    );
  });

  group('ApiMembersRepository — removeMember', () {
    test('204 No Content completes without error', () async {
      final repo = _makeApiRepo((_) => http.Response('', 204));
      await repo.removeMember(groupId: 'g1', memberId: 'm2');
    });

    test(
      'cannot_remove_owner maps to MemberRemovalBlockedException(isOwner)',
      () async {
        final repo = _makeApiRepoError('cannot_remove_owner', status: 400);
        expect(
          () => repo.removeMember(groupId: 'g1', memberId: 'm1'),
          throwsA(
            isA<MemberRemovalBlockedException>().having(
              (e) => e.reason,
              'reason',
              MemberRemovalBlockReason.isOwner,
            ),
          ),
        );
      },
    );

    test(
      'member_has_pending_payments maps to MemberRemovalBlockedException(pendingPayments)',
      () async {
        final repo = _makeApiRepoError(
          'member_has_pending_payments',
          status: 400,
        );
        expect(
          () => repo.removeMember(groupId: 'g1', memberId: 'm2'),
          throwsA(
            isA<MemberRemovalBlockedException>().having(
              (e) => e.reason,
              'reason',
              MemberRemovalBlockReason.pendingPayments,
            ),
          ),
        );
      },
    );

    test(
      'cannot_remove_last_treasurer maps to MemberRemovalBlockedException(lastTreasurer)',
      () async {
        final repo = _makeApiRepoError(
          'cannot_remove_last_treasurer',
          status: 400,
        );
        expect(
          () => repo.removeMember(groupId: 'g1', memberId: 'm1'),
          throwsA(
            isA<MemberRemovalBlockedException>().having(
              (e) => e.reason,
              'reason',
              MemberRemovalBlockReason.lastTreasurer,
            ),
          ),
        );
      },
    );

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.removeMember(groupId: 'g-missing', memberId: 'm1'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('forbidden maps to PermissionDeniedException', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.removeMember(groupId: 'g1', memberId: 'm2'),
        throwsA(isA<PermissionDeniedException>()),
      );
    });
  });

  group('ApiMembersRepository all PaymentStatus strings', () {
    for (final (raw, expected) in [
      ('notSubmitted', PaymentStatus.notSubmitted),
      ('pendingVerification', PaymentStatus.pendingVerification),
      ('verified', PaymentStatus.verified),
      ('rejected', PaymentStatus.rejected),
      ('overdue', PaymentStatus.overdue),
    ]) {
      test('$raw parses correctly', () async {
        final repo = _makeApiRepo(
          (_) => http.Response(
            jsonEncode([_memberJson(currentPeriodStatus: raw)]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        final members = await repo.getMembers(groupId: 'g1');
        expect(members.first.currentPeriodStatus, equals(expected));
      });
    }
  });
}
