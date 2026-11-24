/// Domain authentication errors for Broke Travelers.
library;

/// Error categories that can occur during authentication operations.
enum AuthErrorCode {
  /// The provided email address or password was invalid.
  invalidCredentials,

  /// An account with the requested email already exists.
  emailAlreadyInUse,

  /// The provided password does not meet minimum strength requirements.
  weakPassword,

  /// A connectivity or transport failure occurred.
  network,

  /// An unknown or unclassified authentication failure occurred.
  unknown,

  /// The account's email address has not yet been verified.
  ///
  /// Returned by the API (HTTP 403 `email_not_verified`) when creating or
  /// joining a group requires a verified email. The Flutter app should prompt
  /// the user to verify their inbox before retrying.
  emailNotVerified,

  /// The user cancelled the authentication operation (e.g. dismissed Google sign-in).
  cancelled,

  /// The operation was blocked or throttled due to too many attempts.
  tooManyRequests,
}

/// Domain exception thrown on authentication failures.
///
/// Contains an [AuthErrorCode] identifying the failure reason. Never includes
/// user credentials or sensitive details in exceptions or messages.
class AuthException implements Exception {
  /// Classification of the authentication error.
  final AuthErrorCode code;

  /// Creates an [AuthException] with [code].
  const AuthException(this.code);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is AuthException && other.code == code);

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'AuthException(code: $code)';
}
