/// Gateway contract for the Firebase identity provider.
library;

import '../../../core/api/id_token_provider.dart';

/// Abstracts Firebase Auth so the API layer is decoupled from Firebase.
///
/// The concrete Firebase implementation arrives in Phase 5.8b.
/// Before that, [UnimplementedAuthGateway] is wired when API is enabled
/// without a real gateway.
///
/// Throws [AuthException] only. Maps provider-specific errors to existing
/// [AuthErrorCode] values.
///
/// Extends [IdTokenProvider] so an [AuthGateway] instance can be passed
/// directly to [ApiClient] without an extra adapter.
abstract interface class AuthGateway implements IdTokenProvider {
  /// Returns the current Firebase user identity, or null if not signed in.
  Future<GatewayIdentity?> currentIdentity();

  /// Returns the current Firebase ID token, or null if not signed in.
  ///
  /// Pass [forceRefresh] = true to force Firebase to re-issue a fresh token.
  @override
  Future<String?> currentIdToken({bool forceRefresh = false});

  /// Signs in a user with [email] and [password] via Firebase.
  ///
  /// Throws [AuthException] on invalid credentials or transport failure.
  Future<void> signInWithEmail({
    required String email,
    required String password,
  });

  /// Registers a new Firebase account with [name], [email], [password].
  ///
  /// Throws [AuthException] if email is taken, password too weak, or network
  /// fails.
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  });

  /// Sends a Firebase password-reset email for [email].
  ///
  /// Completes normally regardless of whether the account exists
  /// (no enumeration).
  Future<void> sendPasswordReset({required String email});

  /// Sends a verification email to the current Firebase user.
  ///
  /// Throws [AuthException] on failure.
  Future<void> sendEmailVerification();

  /// Reloads the Firebase user and force-refreshes the ID token.
  ///
  /// Returns `true` if the email is verified, `false` otherwise.
  Future<bool> reloadAndRefreshVerification();

  /// Authenticates with Firebase via Google Sign-In.
  ///
  /// Throws [AuthException] on cancellation, configuration error, or transport failure.
  Future<void> signInWithGoogle();

  /// Signs out the current Firebase user.
  Future<void> signOut();
}

/// Minimal Firebase identity returned by [AuthGateway.currentIdentity].
class GatewayIdentity {
  /// Firebase UID.
  final String uid;

  /// Display name, if set.
  final String? displayName;

  /// Email address.
  final String? email;

  /// Whether the account's email address has been verified.
  final bool emailVerified;

  /// Creates a [GatewayIdentity].
  const GatewayIdentity({
    required this.uid,
    this.displayName,
    this.email,
    this.emailVerified = false,
  });
}
