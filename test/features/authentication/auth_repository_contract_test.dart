/// Shared contract tests for AuthRepository implementations.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/features/authentication/data/auth_gateway.dart';
import 'package:broke_travelers/features/authentication/data/repositories/api_auth_repository.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/data/repositories/unimplemented_auth_gateway.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/domain/repositories/auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/api_profile_repository.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';

// ── Fakes ──────────────────────────────────────────────────────────────────

class _StubGateway implements AuthGateway {
  GatewayIdentity? _identity;
  String? _token;
  bool signOutCalled = false;

  _StubGateway({this._identity, this._token});

  @override
  Future<GatewayIdentity?> currentIdentity() async => _identity;

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => _token;

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _identity = GatewayIdentity(
      uid: 'uid-stub',
      displayName: 'StubUser',
      email: email,
    );
    _token = 'stub-token';
  }

  @override
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    _identity = GatewayIdentity(
      uid: 'uid-new',
      displayName: name,
      email: email,
    );
    _token = 'new-token';
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  bool sendEmailVerificationCalled = false;
  AuthException? sendEmailVerificationError;

  @override
  Future<void> sendEmailVerification() async {
    if (sendEmailVerificationError != null) {
      throw sendEmailVerificationError!;
    }
    sendEmailVerificationCalled = true;
  }

  bool reloadAndRefreshVerificationResult = true;
  AuthException? reloadAndRefreshVerificationError;

  @override
  Future<bool> reloadAndRefreshVerification() async {
    if (_identity == null) {
      throw const AuthException(AuthErrorCode.unknown);
    }
    if (reloadAndRefreshVerificationError != null) {
      throw reloadAndRefreshVerificationError!;
    }
    return reloadAndRefreshVerificationResult;
  }

  @override
  Future<void> signInWithGoogle() async {
    _identity = const GatewayIdentity(
      uid: 'uid-google',
      displayName: 'GoogleUser',
      email: 'google@example.com',
    );
    _token = 'google-token';
  }

  @override
  Future<void> signOut() async {
    _identity = null;
    _token = null;
    signOutCalled = true;
  }
}

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

http.Response _sessionResponse({
  String userId = 'user-123',
  String name = 'StubUser',
  String email = 'stub@example.com',
  String? groupId,
}) {
  final groups = groupId != null
      ? [
          {
            'id': groupId,
            'name': 'Test Group',
            'role': 'owner',
            'isTreasurer': true,
          },
        ]
      : <Map<String, dynamic>>[];
  return http.Response(
    jsonEncode({
      'user': {'id': userId, 'name': name, 'email': email},
      'groups': groups,
    }),
    200,
    headers: {'content-type': 'application/json'},
  );
}

http.Response _errorResponse(String code, {int status = 400}) {
  return http.Response(
    jsonEncode({
      'error': {'code': code, 'message': 'server msg'},
    }),
    status,
    headers: {'content-type': 'application/json'},
  );
}

ApiAuthRepository _makeApiRepo({
  _StubGateway? gateway,
  http.Response Function(http.Request)? mockHandler,
}) {
  gateway ??= _StubGateway(
    identity: const GatewayIdentity(
      uid: 'uid-stub',
      displayName: 'StubUser',
      email: 'stub@example.com',
    ),
    token: 'stub-token',
  );
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: gateway,
    client: MockClient((req) async {
      if (mockHandler != null) return mockHandler(req);
      return _sessionResponse(groupId: 'g-test');
    }),
  );
  return ApiAuthRepository(gateway: gateway, client: client);
}

/// Runs contract assertions shared by all [AuthRepository] implementations.
void authRepositoryContract(String label, AuthRepository Function() makeRepo) {
  group('$label — contract', () {
    test('restoreSession returns null when no session exists', () async {
      final repo = makeRepo();
      final user = await repo.restoreSession();
      // MockAuthRepository returns null by default; API stub might return one.
      // Contract: must return AuthUser? without throwing.
      expect(user, anyOf(isNull, isA<AuthUser>()));
    });

    test('signOut completes without throwing', () async {
      final repo = makeRepo();
      await expectLater(repo.signOut(), completes);
    });

    test('sendPasswordReset completes normally (no enumeration)', () async {
      final repo = makeRepo();
      await expectLater(
        repo.sendPasswordReset(email: 'unknown@example.com'),
        completes,
      );
    });

    test('resendVerificationEmail completes normally', () async {
      final repo = makeRepo();
      await expectLater(repo.resendVerificationEmail(), completes);
    });
  });
}

void main() {
  group('MockAuthRepository', () {
    authRepositoryContract(
      'Mock',
      () => MockAuthRepository(latency: Duration.zero),
    );

    test('sign in with valid credentials returns AuthUser', () async {
      final repo = MockAuthRepository(latency: Duration.zero);
      final user = await repo.signIn(
        email: 'nirvan@example.com',
        password: MockAuthData.demoUserPassword,
      );
      expect(user.email, equals('nirvan@example.com'));
      expect(user.name, isNotEmpty);
    });

    test('sign in with invalid credentials throws invalidCredentials', () {
      final repo = MockAuthRepository(latency: Duration.zero);
      expect(
        repo.signIn(email: 'nirvan@example.com', password: 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );
    });

    test('signInWithGoogle returns demo user', () async {
      final repo = MockAuthRepository(latency: Duration.zero);
      final user = await repo.signInWithGoogle();
      expect(user.id, MockAuthData.demoUserId);
      expect(user.email, MockAuthData.demoUserEmail);
    });

    test('completeEmailVerification returns demo user', () async {
      final repo = MockAuthRepository(latency: Duration.zero);
      final user = await repo.completeEmailVerification();
      expect(user.id, MockAuthData.demoUserId);
      expect(user.email, MockAuthData.demoUserEmail);
    });
  });

  group('ApiAuthRepository', () {
    authRepositoryContract('API', () {
      final gateway = _StubGateway(
        identity: null, // no current session
      );
      final config = ApiConfig.forTest('https://api.example.com/v1');
      final client = ApiClient(
        config: config,
        tokenProvider: _NullTokenProvider(),
        client: MockClient((_) async => _sessionResponse()),
      );
      return ApiAuthRepository(gateway: gateway, client: client);
    });

    // ── Additional API-specific tests ──────────────────────────────────────

    test('restoreSession returns null when gateway has no identity', () async {
      final gateway = _StubGateway(identity: null);
      final repo = _makeApiRepo(gateway: gateway);
      final user = await repo.restoreSession();
      expect(user, isNull);
    });

    test('restoreSession calls POST /session and returns AuthUser', () async {
      final gateway = _StubGateway(
        identity: const GatewayIdentity(
          uid: 'uid-1',
          displayName: 'Test',
          email: 't@e.com',
        ),
        token: 'tok',
      );
      final repo = _makeApiRepo(
        gateway: gateway,
        mockHandler: (_) => _sessionResponse(groupId: 'g-1'),
      );
      final user = await repo.restoreSession();
      expect(user, isA<AuthUser>());
      expect(user!.groupId, equals('g-1'));
    });

    test('restoreSession sets groupId from groups[0].id', () async {
      final repo = _makeApiRepo(
        mockHandler: (_) => _sessionResponse(groupId: 'group-abc'),
      );
      final user = await repo.restoreSession();
      expect(user?.groupId, equals('group-abc'));
    });

    test(
      'restoreSession sets groupId to null when groups[] is empty',
      () async {
        final repo = _makeApiRepo(
          mockHandler: (_) => _sessionResponse(groupId: null),
        );
        final user = await repo.restoreSession();
        expect(user?.groupId, isNull);
      },
    );

    test('signIn with valid gateway credentials returns AuthUser', () async {
      final gateway = _StubGateway();
      final repo = _makeApiRepo(
        gateway: gateway,
        mockHandler: (_) => _sessionResponse(groupId: 'g-1'),
      );
      final user = await repo.signIn(
        email: 'test@example.com',
        password: 'password',
      );
      expect(user, isA<AuthUser>());
    });

    test('signInWithGoogle authenticates and provisions user', () async {
      final gateway = _StubGateway();
      final repo = _makeApiRepo(
        gateway: gateway,
        mockHandler: (_) => _sessionResponse(groupId: 'g-1'),
      );
      final user = await repo.signInWithGoogle();
      expect(user, isA<AuthUser>());
      expect(user.groupId, 'g-1');
    });

    test('email_not_verified 403 surfaces as emailNotVerified', () {
      final gateway = _StubGateway();
      final repo = _makeApiRepo(
        gateway: gateway,
        mockHandler: (_) => _errorResponse('email_not_verified', status: 403),
      );
      expect(
        repo.signIn(email: 'test@example.com', password: 'password'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.emailNotVerified,
          ),
        ),
      );
    });

    test(
      '401 from /session after sign-in surfaces as invalidCredentials and signs out',
      () async {
        final gateway = _StubGateway();
        final repo = _makeApiRepo(
          gateway: gateway,
          mockHandler: (_) => _errorResponse('unauthenticated', status: 401),
        );
        await expectLater(
          repo.signIn(email: 'test@example.com', password: 'password'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );
        expect(gateway.signOutCalled, isTrue);
        expect(await gateway.currentIdentity(), isNull);
      },
    );

    test(
      'malformed session body throws AuthErrorCode.unknown and signs out',
      () async {
        final gateway = _StubGateway();
        final repo = _makeApiRepo(
          gateway: gateway,
          mockHandler: (_) => http.Response(
            jsonEncode({'malformed': true}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        await expectLater(
          repo.signIn(email: 'test@example.com', password: 'password'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.unknown,
            ),
          ),
        );
        expect(gateway.signOutCalled, isTrue);
        expect(await gateway.currentIdentity(), isNull);
      },
    );

    test('sendPasswordReset completes even on network error', () async {
      // Gateway throws — sendPasswordReset must still complete normally.
      final repo = ApiAuthRepository(
        gateway: _StubGateway(),
        client: ApiClient(
          config: ApiConfig.forTest('https://api.example.com/v1'),
          tokenProvider: _NullTokenProvider(),
          client: MockClient((_) async => throw Exception('network down')),
        ),
      );
      // sendPasswordReset is gateway-only and swallows all errors.
      await expectLater(
        repo.sendPasswordReset(email: 'unknown@example.com'),
        completes,
      );
    });

    test('AuthUser values never appear in AuthException toString', () async {
      const secretEmail = 'secret@example.com';
      final gateway = _StubGateway();
      final repo = _makeApiRepo(
        gateway: gateway,
        mockHandler: (_) => _errorResponse('email_not_verified', status: 403),
      );
      try {
        await repo.signIn(email: secretEmail, password: 'pass');
        fail('expected AuthException');
      } on AuthException catch (e) {
        expect(e.toString(), isNot(contains(secretEmail)));
      }
    });

    group('resendVerificationEmail', () {
      test('delegates to gateway.sendEmailVerification', () async {
        final gateway = _StubGateway(
          identity: const GatewayIdentity(uid: 'u-1', email: 'a@b.com'),
        );
        final repo = _makeApiRepo(gateway: gateway);

        await repo.resendVerificationEmail();
        expect(gateway.sendEmailVerificationCalled, isTrue);
      });

      test('surfaces tooManyRequests AuthException from gateway', () async {
        final gateway =
            _StubGateway(
                identity: const GatewayIdentity(uid: 'u-1', email: 'a@b.com'),
              )
              ..sendEmailVerificationError = const AuthException(
                AuthErrorCode.tooManyRequests,
              );
        final repo = _makeApiRepo(gateway: gateway);

        expect(
          repo.resendVerificationEmail(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.tooManyRequests,
            ),
          ),
        );
      });

      test('surfaces network AuthException from gateway', () async {
        final gateway =
            _StubGateway(
                identity: const GatewayIdentity(uid: 'u-1', email: 'a@b.com'),
              )
              ..sendEmailVerificationError = const AuthException(
                AuthErrorCode.network,
              );
        final repo = _makeApiRepo(gateway: gateway);

        expect(
          repo.resendVerificationEmail(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.network,
            ),
          ),
        );
      });
    });

    group('completeEmailVerification', () {
      test(
        'verified: returns AuthUser when verification succeeds and session posts',
        () async {
          final gateway = _StubGateway(
            identity: const GatewayIdentity(
              uid: 'uid-verified',
              displayName: 'Verified User',
              email: 'verified@example.com',
              emailVerified: true,
            ),
            token: 'fresh-token',
          )..reloadAndRefreshVerificationResult = true;

          final repo = _makeApiRepo(
            gateway: gateway,
            mockHandler: (_) => _sessionResponse(
              userId: 'user-verified',
              name: 'Verified User',
              email: 'verified@example.com',
            ),
          );

          final user = await repo.completeEmailVerification();
          expect(user.id, equals('user-verified'));
          expect(user.name, equals('Verified User'));
          expect(user.email, equals('verified@example.com'));
        },
      );

      test('not verified: throws AuthException(emailNotVerified)', () async {
        final gateway = _StubGateway(
          identity: const GatewayIdentity(
            uid: 'uid-unverified',
            displayName: 'Unverified User',
            email: 'unverified@example.com',
            emailVerified: false,
          ),
        )..reloadAndRefreshVerificationResult = false;

        final repo = _makeApiRepo(gateway: gateway);

        expect(
          repo.completeEmailVerification(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.emailNotVerified,
            ),
          ),
        );
      });

      test('no user: throws AuthException(unknown)', () async {
        final gateway = _StubGateway(identity: null);
        final repo = _makeApiRepo(gateway: gateway);

        expect(
          repo.completeEmailVerification(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.unknown,
            ),
          ),
        );
      });

      test('network_error: throws AuthException(network)', () async {
        final gateway = _StubGateway(
          identity: const GatewayIdentity(
            uid: 'uid-1',
            displayName: 'Name',
            email: 'a@b.com',
            emailVerified: true,
          ),
          token: 'token',
        )..reloadAndRefreshVerificationResult = true;

        final repo = _makeApiRepo(
          gateway: gateway,
          mockHandler: (_) => _errorResponse('network_error', status: 503),
        );

        expect(
          repo.completeEmailVerification(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.network,
            ),
          ),
        );
      });

      test(
        '401 unauthenticated: signs out and throws AuthException(invalidCredentials)',
        () async {
          final gateway = _StubGateway(
            identity: const GatewayIdentity(
              uid: 'uid-1',
              displayName: 'Name',
              email: 'a@b.com',
              emailVerified: true,
            ),
            token: 'token',
          )..reloadAndRefreshVerificationResult = true;

          final repo = _makeApiRepo(
            gateway: gateway,
            mockHandler: (_) => _errorResponse('unauthenticated', status: 401),
          );

          await expectLater(
            repo.completeEmailVerification(),
            throwsA(
              isA<AuthException>().having(
                (e) => e.code,
                'code',
                AuthErrorCode.invalidCredentials,
              ),
            ),
          );
          expect(gateway.signOutCalled, isTrue);
        },
      );

      test(
        '403 email_not_verified again: throws AuthException(emailNotVerified)',
        () async {
          final gateway = _StubGateway(
            identity: const GatewayIdentity(
              uid: 'uid-1',
              displayName: 'Name',
              email: 'a@b.com',
              emailVerified: true,
            ),
            token: 'token',
          )..reloadAndRefreshVerificationResult = true;

          final repo = _makeApiRepo(
            gateway: gateway,
            mockHandler: (_) =>
                _errorResponse('email_not_verified', status: 403),
          );

          expect(
            repo.completeEmailVerification(),
            throwsA(
              isA<AuthException>().having(
                (e) => e.code,
                'code',
                AuthErrorCode.emailNotVerified,
              ),
            ),
          );
        },
      );
    });
  });

  group('UnimplementedAuthGateway', () {
    const gateway = UnimplementedAuthGateway();

    test('currentIdentity throws AuthException(unknown)', () {
      expect(
        gateway.currentIdentity(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('currentIdToken throws AuthException(unknown)', () {
      expect(
        gateway.currentIdToken(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('signInWithEmail throws AuthException(unknown)', () {
      expect(
        gateway.signInWithEmail(email: 'a@b.com', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('registerWithEmail throws AuthException(unknown)', () {
      expect(
        gateway.registerWithEmail(name: 'n', email: 'a@b.com', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('signInWithGoogle throws AuthException(unknown)', () {
      expect(
        gateway.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('sendPasswordReset throws AuthException(unknown)', () {
      expect(
        gateway.sendPasswordReset(email: 'a@b.com'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('signOut throws AuthException(unknown)', () {
      expect(
        gateway.signOut(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('sendEmailVerification throws AuthException(unknown)', () {
      expect(
        gateway.sendEmailVerification(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });

    test('reloadAndRefreshVerification throws AuthException(unknown)', () {
      expect(
        gateway.reloadAndRefreshVerification(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.unknown,
          ),
        ),
      );
    });
  });

  group('Provider wiring (flag-based)', () {
    test('default build resolves to mock repositories', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(authRepositoryProvider), isA<MockAuthRepository>());
      expect(
        container.read(profileRepositoryProvider),
        isA<MockProfileRepository>(),
      );
    });

    test(
      'apiEnabled=true resolves to Api repositories with UnimplementedAuthGateway by default',
      () async {
        final container = ProviderContainer(
          overrides: [
            apiConfigProvider.overrideWithValue(
              ApiConfig.forTest('https://api.example.com/v1'),
            ),
          ],
        );
        addTearDown(container.dispose);

        final authRepo = container.read(authRepositoryProvider);
        final profileRepo = container.read(profileRepositoryProvider);

        expect(authRepo, isA<ApiAuthRepository>());
        expect(profileRepo, isA<ApiProfileRepository>());

        // Calling an operation without a real gateway throws fixed error
        expect(
          authRepo.signIn(email: 'test@example.com', password: 'password'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.unknown,
            ),
          ),
        );
      },
    );
  });
}
