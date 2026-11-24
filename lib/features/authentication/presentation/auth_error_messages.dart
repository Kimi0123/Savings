/// User-facing presentation messages for authentication errors.
library;

import '../domain/auth_exception.dart';

/// Returns a user-friendly error message corresponding to [code], or null
/// if the error should be handled silently without displaying an error message
/// (e.g. user cancelled Google sign-in).
String? authErrorMessage(AuthErrorCode code) {
  switch (code) {
    case AuthErrorCode.invalidCredentials:
      return 'Incorrect email or password.';
    case AuthErrorCode.emailAlreadyInUse:
      return 'An account with this email already exists.';
    case AuthErrorCode.weakPassword:
      return 'Choose a stronger password.';
    case AuthErrorCode.network:
      return 'Network error. Check your connection and try again.';
    case AuthErrorCode.unknown:
      return 'Something went wrong. Please try again.';
    case AuthErrorCode.emailNotVerified:
      return 'Please verify your email address before joining or creating a group.';
    case AuthErrorCode.cancelled:
      return null;
    case AuthErrorCode.tooManyRequests:
      return 'Too many attempts. Please wait a few minutes and try again.';
  }
}
