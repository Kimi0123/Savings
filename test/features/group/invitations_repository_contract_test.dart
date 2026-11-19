/// Contract and mapping tests for [InvitationsRepository] implementations.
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
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/group/data/repositories/api_invitations_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/group/domain/entities/invitation.dart';
import 'package:broke_travelers/features/group/domain/repositories/invitations_repository.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

Map<String, dynamic> _invitationJson({
  String id = 'inv-1',
  String code = 'ABCDEFGH',
  String status = 'pending',
  String createdAt = '2026-09-01T00:00:00.000Z',
  String expiresAt = '2026-09-08T00:00:00.000Z',
}) {
  return {
    'id': id,
    'code': code,
    'status': status,
    'createdAt': createdAt,
    'expiresAt': expiresAt,
  };
}

Map<String, dynamic> _groupJson() {
  return {
    'id': 'g1',
    'name': 'Himalayan Crew',
    'monthlyContributionPaisa': 70000,
    'dueDay': 5,
    'memberCount': 4,
    'createdAt': '2026-09-01T00:00:00.000Z',
  };
}

ApiInvitationsRepository _makeApiRepo(
  http.Response Function(http.Request request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient((request) async => handler(request)),
  );
  return ApiInvitationsRepository(client: client);
}

ApiInvitationsRepository _makeApiRepoError(String code, {int status = 400}) {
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
  return ApiInvitationsRepository(client: client);
}

void main() {
  group('InvitationsRepository Contract', () {
    final fixtures = <(String, InvitationsRepository Function())>[
      (
        'Mock',
        () {
          final store = MockGroupStore();
          return MockInvitationsRepository(
            store: store,
            currentUser: () => const AuthUser(
              id: 'u-demo', // owner in seed g1
              name: 'Nirvan',
              email: 'nirvan@example.com',
            ),
            now: () => DateTime(2026, 11, 15),
          );
        },
      ),
      (
        'API',
        () => _makeApiRepo((request) {
          if (request.method == 'GET' &&
              request.url.path.endsWith('/invitations')) {
            return http.Response(
              jsonEncode([_invitationJson()]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'POST' &&
              request.url.path.endsWith('/invitations')) {
            return http.Response(
              jsonEncode(_invitationJson(id: 'inv-created', code: 'NEWCODE1')),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'DELETE') {
            return http.Response('', 204);
          }
          if (request.method == 'POST' &&
              request.url.path.endsWith('/invitations/accept')) {
            return http.Response(
              jsonEncode({'group': _groupJson(), 'membershipId': 'm-new'}),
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
        test(
          'getInvitations returns invitations with groupId from argument',
          () async {
            final repo = factory();
            final list = await repo.getInvitations(groupId: 'g1');
            expect(list, isNotEmpty);
            expect(list.first.groupId, equals('g1'));
            expect(list.first.status, equals(InvitationStatus.pending));
          },
        );

        test('createInvitation returns created invitation', () async {
          final repo = factory();
          final inv = await repo.createInvitation(groupId: 'g1');
          expect(inv.groupId, equals('g1'));
          expect(inv.status, equals(InvitationStatus.pending));
          expect(inv.code, isNotEmpty);
        });

        test('revokeInvitation completes without error', () async {
          final repo = factory();
          // Mock seed has invitation 'i1'; API uses any id via DELETE
          await repo.revokeInvitation(
            groupId: 'g1',
            invitationId: name == 'Mock' ? 'i1' : 'inv-1',
          );
        });
      });
    }

    test('acceptInvitation returns group on success', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode({'group': _groupJson(), 'membershipId': 'm-new'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final group = await repo.acceptInvitation(code: 'ABCDEFGH');
      expect(group.id, equals('g1'));
      expect(group.name, equals('Himalayan Crew'));
    });

    test('acceptInvitation normalizes code before sending request', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) {
        captured = request;
        return http.Response(
          jsonEncode({'group': _groupJson(), 'membershipId': 'm-new'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.acceptInvitation(code: 'ABCD-EFGH');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['code'], equals('ABCDEFGH'));
    });
  });

  group('ApiInvitationsRepository Error Mappings', () {
    test(
      'invalid_invitation_code maps to InvitationException.invalidCode',
      () async {
        final repo = _makeApiRepoError('invalid_invitation_code', status: 400);
        expect(
          () => repo.acceptInvitation(code: 'BADCODE1'),
          throwsA(
            isA<InvitationException>().having(
              (e) => e.code,
              'code',
              InvitationErrorCode.invalidCode,
            ),
          ),
        );
      },
    );

    test(
      'already_in_group maps to InvitationException.alreadyInGroup',
      () async {
        final repo = _makeApiRepoError('already_in_group', status: 409);
        expect(
          () => repo.acceptInvitation(code: 'ALREADY1'),
          throwsA(
            isA<InvitationException>().having(
              (e) => e.code,
              'code',
              InvitationErrorCode.alreadyInGroup,
            ),
          ),
        );
      },
    );

    test(
      'too_many_attempts maps to InvitationException.tooManyAttempts',
      () async {
        final repo = _makeApiRepoError('too_many_attempts', status: 429);
        expect(
          () => repo.acceptInvitation(code: 'RATE1234'),
          throwsA(
            isA<InvitationException>().having(
              (e) => e.code,
              'code',
              InvitationErrorCode.tooManyAttempts,
            ),
          ),
        );
      },
    );

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getInvitations(groupId: 'g-unknown'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('forbidden maps to PermissionDeniedException', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.createInvitation(groupId: 'g1'),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('invitation_not_revocable remains ApiException', () async {
      final repo = _makeApiRepoError('invitation_not_revocable', status: 409);
      expect(
        () => repo.revokeInvitation(groupId: 'g1', invitationId: 'inv-1'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'invitation_not_revocable',
          ),
        ),
      );
    });
  });

  group('ApiInvitationsRepository DTO and Status Parsing', () {
    test('all valid status strings parse correctly', () async {
      for (final status in ['pending', 'accepted', 'revoked', 'expired']) {
        final repo = _makeApiRepo(
          (_) => http.Response(
            jsonEncode([_invitationJson(status: status)]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        final list = await repo.getInvitations(groupId: 'g1');
        expect(list.first.status.name, equals(status));
      }
    });

    test(
      'unknown status string throws invalid_response, never ArgumentError',
      () async {
        final repo = _makeApiRepo(
          (_) => http.Response(
            jsonEncode([_invitationJson(status: 'cancelled')]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        expect(
          () => repo.getInvitations(groupId: 'g1'),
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

    test('missing code throws invalid_response', () async {
      final badJson = _invitationJson()..remove('code');
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode([badJson]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.getInvitations(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('accept response missing group throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) => http.Response(
          jsonEncode({'membershipId': 'm-1'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(
        () => repo.acceptInvitation(code: 'CODE1234'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test(
      '204 No Content with empty body on revokeInvitation succeeds',
      () async {
        final repo = _makeApiRepo((_) => http.Response('', 204));
        await repo.revokeInvitation(groupId: 'g1', invitationId: 'inv-1');
      },
    );
  });
}
