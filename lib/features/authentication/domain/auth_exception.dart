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
}

/// Domain exception thrown on authentication failures.
///
/// Contains an [AuthErrorCode] identifying the failure reason. Never includes
/// user credentials or sensitive details in exceptions or messages.
class AuthException implements Exception {
  /// Classification of the authentication error.
  final AuthErrorCode code;

  /// Optional custom message for this exception.
  final String? _message;

  /// Creates an [AuthException] with [code] and optional custom message.
  const AuthException(this.code, [this._message]);

  /// Returns a user-friendly error message.
  String get message {
    if (_message != null && _message.isNotEmpty) return _message;
    switch (code) {
      case AuthErrorCode.invalidCredentials:
        return 'Invalid email or password.';
      case AuthErrorCode.emailAlreadyInUse:
        return 'An account with this email already exists.';
      case AuthErrorCode.weakPassword:
        return 'Password must be at least 8 characters with a letter and a number.';
      case AuthErrorCode.network:
        return 'Network connection error. Please try again.';
      case AuthErrorCode.unknown:
        return 'An unexpected error occurred. Please try again.';
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is AuthException && other.code == code);

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'AuthException(code: $code)';
}
