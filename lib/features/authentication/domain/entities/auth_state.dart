/// Domain authentication states for Broke Travelers.
library;

import 'auth_user.dart';

/// Sealed class hierarchy representing current authentication state.
sealed class AuthState {
  const AuthState();

  /// Session is being restored on startup.
  const factory AuthState.initializing() = AuthInitializing;

  /// No user is currently authenticated.
  const factory AuthState.unauthenticated() = Unauthenticated;

  /// A user has been authenticated.
  const factory AuthState.authenticated(AuthUser user) = Authenticated;
}

/// The session is being restored or determined on application startup.
final class AuthInitializing extends AuthState {
  /// Creates an [AuthInitializing] state.
  const AuthInitializing();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AuthInitializing;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'AuthState.initializing()';
}

/// No user is currently authenticated.
final class Unauthenticated extends AuthState {
  /// Creates an [Unauthenticated] state.
  const Unauthenticated();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Unauthenticated;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'AuthState.unauthenticated()';
}

/// A user has been authenticated.
final class Authenticated extends AuthState {
  /// The authenticated user record.
  final AuthUser user;

  /// Creates an [Authenticated] state with [user].
  const Authenticated(this.user);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Authenticated && other.user == user);

  @override
  int get hashCode => user.hashCode;

  @override
  String toString() => 'AuthState.authenticated(user: ${user.id})';
}
