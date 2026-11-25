/// Domain contract for authentication operations in Broke Travelers.
library;

import '../entities/auth_user.dart';

/// Abstract contract managing authentication lifecycle, credential verification,
/// session restoration, and user sign-out.
abstract interface class AuthRepository {
  /// Restores an existing authenticated session, or returns null if unauthenticated.
  Future<AuthUser?> restoreSession();

  /// Reloads the authenticated user from the source of truth.
  Future<AuthUser> refreshCurrentUser();

  /// Authenticates an existing user using their email and password.
  ///
  /// Throws [AuthException] on invalid credentials or transport failure.
  Future<AuthUser> signIn({required String email, required String password});

  /// Registers a new user account with the supplied details.
  ///
  /// Throws [AuthException] if the email is taken, password is weak, or network fails.
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  });

  /// Dispatches password reset instructions for the specified email.
  ///
  /// Completes normally regardless of account existence to prevent enumeration.
  Future<void> sendPasswordReset({required String email});

  /// Requests a fresh verification email for the current unverified user.
  ///
  /// Throws [AuthException] on rate-limiting or delivery failure.
  Future<void> resendVerificationEmail();

  /// Reloads verification status, force-refreshes the identity token, and
  /// establishes the application session if verified.
  ///
  /// Throws [AuthException] with [AuthErrorCode.emailNotVerified] if still unverified.
  Future<AuthUser> completeEmailVerification();

  /// Authenticates using Google Sign-In.
  ///
  /// Throws [AuthException] on cancellation, configuration error, or transport failure.
  Future<AuthUser> signInWithGoogle();

  /// Terminates the current session and signs out the user.
  Future<void> signOut();
}
