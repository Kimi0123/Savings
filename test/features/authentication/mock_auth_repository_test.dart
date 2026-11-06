import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';

void main() {
  group('MockAuthRepository', () {
    test(
      'demo sign-in succeeds and is case and whitespace insensitive',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);

        final user = await repo.signIn(
          email: '  NIRVAN@EXAMPLE.COM  ',
          password: MockAuthData.demoUserPassword,
        );

        expect(user.id, MockAuthData.demoUserId);
        expect(user.name, MockAuthData.demoUserName);
        expect(user.email, MockAuthData.demoUserEmail);
        expect(user.groupId, MockAuthData.demoUserGroupId);
        expect(user.hasGroup, isTrue);

        final restored = await repo.restoreSession();
        expect(restored, equals(user));
      },
    );

    test(
      'wrong password and unknown email throw identical invalidCredentials exception',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);

        // Wrong password for existing user
        expect(
          () => repo.signIn(
            email: MockAuthData.demoUserEmail,
            password: 'WrongPassword123',
          ),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );

        // Unknown email
        expect(
          () => repo.signIn(
            email: 'nonexistent@example.com',
            password: 'AnyPassword123',
          ),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );
      },
    );

    test('register creates a new user without group association', () async {
      final repo = MockAuthRepository(latency: Duration.zero);

      final newUser = await repo.register(
        name: 'Aayush Shrestha',
        email: 'Aayush@Example.Com',
        password: 'ValidPassword1',
      );

      expect(newUser.id, startsWith('u-'));
      expect(newUser.name, 'Aayush Shrestha');
      expect(newUser.email, 'aayush@example.com');
      expect(newUser.groupId, isNull);
      expect(newUser.hasGroup, isFalse);

      final restored = await repo.restoreSession();
      expect(restored, equals(newUser));
    });

    test(
      'register rejects duplicate emails regardless of casing or whitespace',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);

        expect(
          () => repo.register(
            name: 'Imposter',
            email: '  nirvan@example.com  ',
            password: 'ValidPassword1',
          ),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.emailAlreadyInUse,
            ),
          ),
        );
      },
    );

    test('register rejects weak passwords', () async {
      final repo = MockAuthRepository(latency: Duration.zero);

      expect(
        () => repo.register(
          name: 'Weak User',
          email: 'weak@example.com',
          password: 'short',
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.weakPassword,
          ),
        ),
      );
    });

    test(
      'sendPasswordReset completes normally for both known and unknown emails',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);

        await expectLater(
          repo.sendPasswordReset(email: MockAuthData.demoUserEmail),
          completes,
        );
        await expectLater(
          repo.sendPasswordReset(email: 'stranger@example.com'),
          completes,
        );
      },
    );

    test('signOut clears the authenticated session', () async {
      final repo = MockAuthRepository(latency: Duration.zero);

      await repo.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      expect(await repo.restoreSession(), isNotNull);

      await repo.signOut();
      expect(await repo.restoreSession(), isNull);
    });

    test('restoredUser initializes session when supplied', () async {
      const customUser = AuthUser(
        id: 'u-custom',
        name: 'Custom',
        email: 'custom@example.com',
      );
      final repo = MockAuthRepository(
        latency: Duration.zero,
        restoredUser: customUser,
      );

      final restored = await repo.restoreSession();
      expect(restored, equals(customUser));
    });

    test('AuthUser and AuthException toString never expose passwords', () {
      const user = AuthUser(id: 'u-1', name: 'Test', email: 'test@example.com');
      expect(user.toString(), isNot(contains(MockAuthData.demoUserPassword)));
      expect(user.toString(), isNot(contains('password')));

      const exception = AuthException(AuthErrorCode.invalidCredentials);
      expect(
        exception.toString(),
        isNot(contains(MockAuthData.demoUserPassword)),
      );
      expect(exception.toString(), isNot(contains('password')));
    });
  });
}
