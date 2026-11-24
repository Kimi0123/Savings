import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:broke_travelers/features/authentication/data/firebase_auth_gateway.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';

class _FakeUser extends Fake implements User {
  @override
  final String uid = 'uid-123';
  @override
  final String? displayName = 'User Name';
  @override
  final String? email = 'user@example.com';
  @override
  bool emailVerified;

  bool sendEmailVerificationCalled = false;
  Exception? sendEmailVerificationError;

  bool reloadCalled = false;
  Exception? reloadError;

  bool getIdTokenCalled = false;
  bool? getIdTokenForceRefresh;
  Exception? getIdTokenError;
  String? idTokenResult;

  _FakeUser({this.emailVerified = false});

  @override
  Future<void> sendEmailVerification([
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    sendEmailVerificationCalled = true;
    if (sendEmailVerificationError != null) throw sendEmailVerificationError!;
  }

  @override
  Future<void> reload() async {
    reloadCalled = true;
    if (reloadError != null) throw reloadError!;
  }

  @override
  Future<String> getIdToken([bool forceRefresh = false]) async {
    getIdTokenCalled = true;
    getIdTokenForceRefresh = forceRefresh;
    if (getIdTokenError != null) throw getIdTokenError!;
    return idTokenResult ?? 'fake-id-token';
  }
}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  User? mockUser;

  _FakeFirebaseAuth({this.mockUser});

  @override
  User? get currentUser => mockUser;
}

void main() {
  group('mapFirebaseAuthExceptionCode', () {
    const expectations = <String, AuthErrorCode>{
      'invalid-credential': AuthErrorCode.invalidCredentials,
      'user-not-found': AuthErrorCode.invalidCredentials,
      'wrong-password': AuthErrorCode.invalidCredentials,
      'invalid-email': AuthErrorCode.invalidCredentials,
      'user-disabled': AuthErrorCode.invalidCredentials,
      'email-already-in-use': AuthErrorCode.emailAlreadyInUse,
      'weak-password': AuthErrorCode.weakPassword,
      'network-request-failed': AuthErrorCode.network,
      'too-many-requests': AuthErrorCode.tooManyRequests,
      'operation-not-allowed': AuthErrorCode.unknown,
      'unknown-error': AuthErrorCode.unknown,
      '': AuthErrorCode.unknown,
    };

    for (final entry in expectations.entries) {
      test('maps code "${entry.key}" to ${entry.value}', () {
        expect(mapFirebaseAuthExceptionCode(entry.key), entry.value);
      });
    }
  });

  group('FirebaseAuthGateway', () {
    test(
      'signInWithGoogle throws AuthException(unknown) when serverClientId is empty',
      () async {
        final gateway = FirebaseAuthGateway(serverClientId: '');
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
      },
    );

    test(
      'signInWithGoogle throws AuthException(unknown) when serverClientId is only whitespace',
      () async {
        final gateway = FirebaseAuthGateway(serverClientId: '   ');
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
      },
    );

    group('sendEmailVerification', () {
      test('calls user.sendEmailVerification and completes', () async {
        final fakeUser = _FakeUser(emailVerified: false);
        final fakeAuth = _FakeFirebaseAuth(mockUser: fakeUser);
        final gateway = FirebaseAuthGateway(
          firebaseAuth: fakeAuth,
          serverClientId: 'x',
        );
        await gateway.sendEmailVerification();
        expect(fakeUser.sendEmailVerificationCalled, isTrue);
      });

      test('maps too-many-requests to tooManyRequests', () {
        final fakeUser = _FakeUser()
          ..sendEmailVerificationError = FirebaseAuthException(
            code: 'too-many-requests',
          );
        final fakeAuth = _FakeFirebaseAuth(mockUser: fakeUser);
        final gateway = FirebaseAuthGateway(
          firebaseAuth: fakeAuth,
          serverClientId: 'x',
        );
        expect(
          gateway.sendEmailVerification(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.tooManyRequests,
            ),
          ),
        );
      });

      test('throws unknown when no current user', () {
        final fakeAuth = _FakeFirebaseAuth(mockUser: null);
        final gateway = FirebaseAuthGateway(
          firebaseAuth: fakeAuth,
          serverClientId: 'x',
        );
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
    });

    group('reloadAndRefreshVerification', () {
      test('returns true when emailVerified after reload', () async {
        final fakeUser = _FakeUser(emailVerified: true);
        final fakeAuth = _FakeFirebaseAuth(mockUser: fakeUser);
        final gateway = FirebaseAuthGateway(
          firebaseAuth: fakeAuth,
          serverClientId: 'x',
        );
        final result = await gateway.reloadAndRefreshVerification();
        expect(result, isTrue);
        expect(fakeUser.reloadCalled, isTrue);
        expect(fakeUser.getIdTokenCalled, isTrue);
        expect(fakeUser.getIdTokenForceRefresh, isTrue);
      });

      test('returns false when emailVerified is false after reload', () async {
        final fakeUser = _FakeUser(emailVerified: false);
        final fakeAuth = _FakeFirebaseAuth(mockUser: fakeUser);
        final gateway = FirebaseAuthGateway(
          firebaseAuth: fakeAuth,
          serverClientId: 'x',
        );
        final result = await gateway.reloadAndRefreshVerification();
        expect(result, isFalse);
      });

      test('throws unknown when no current user', () {
        final fakeAuth = _FakeFirebaseAuth(mockUser: null);
        final gateway = FirebaseAuthGateway(
          firebaseAuth: fakeAuth,
          serverClientId: 'x',
        );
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
  });
}
