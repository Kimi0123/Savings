import 'package:flutter_test/flutter_test.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/presentation/auth_error_messages.dart';

void main() {
  group('authErrorMessage', () {
    test('covers all AuthErrorCode values with expected fixed texts', () {
      expect(
        authErrorMessage(AuthErrorCode.invalidCredentials),
        'Incorrect email or password.',
      );
      expect(
        authErrorMessage(AuthErrorCode.emailAlreadyInUse),
        'An account with this email already exists.',
      );
      expect(
        authErrorMessage(AuthErrorCode.weakPassword),
        'Choose a stronger password.',
      );
      expect(
        authErrorMessage(AuthErrorCode.network),
        'Network error. Check your connection and try again.',
      );
      expect(
        authErrorMessage(AuthErrorCode.unknown),
        'Something went wrong. Please try again.',
      );
      expect(
        authErrorMessage(AuthErrorCode.emailNotVerified),
        'Please verify your email address before joining or creating a group.',
      );
      expect(authErrorMessage(AuthErrorCode.cancelled), isNull);
    });
  });
}
