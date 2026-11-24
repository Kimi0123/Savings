import 'package:flutter_test/flutter_test.dart';
import 'package:broke_travelers/features/authentication/data/firebase_auth_gateway.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';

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
  });
}
