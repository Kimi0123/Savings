/// Riverpod providers for authentication state management.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notifications/presentation/providers/updates_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../transactions/presentation/providers/transactions_providers.dart';
import '../../data/repositories/mock_auth_repository.dart';
import '../../domain/auth_exception.dart';
import '../../domain/entities/auth_state.dart';
import '../../domain/repositories/auth_repository.dart';

/// Exposes the active [AuthRepository] instance.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return MockAuthRepository();
});

/// Notifier managing authentication state and actions.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    Future.microtask(() => _restoreSession(repository));
    return const AuthInitializing();
  }

  Future<void> _restoreSession(AuthRepository repository) async {
    try {
      final user = await repository.restoreSession();
      if (!ref.mounted) return;
      if (user != null) {
        state = Authenticated(user);
      } else {
        state = const Unauthenticated();
      }
    } catch (_) {
      if (ref.mounted) {
        state = const Unauthenticated();
      }
    }
  }

  /// Attempts to sign in with [email] and [password].
  ///
  /// Updates state to [Authenticated] on success; rethrows [AuthException] on failure.
  Future<void> signIn({required String email, required String password}) async {
    final repository = ref.read(authRepositoryProvider);
    try {
      final user = await repository.signIn(email: email, password: password);
      state = Authenticated(user);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  /// Registers a new user account with [name], [email], and [password].
  ///
  /// Updates state to [Authenticated] on success; rethrows [AuthException] on failure.
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final repository = ref.read(authRepositoryProvider);
    try {
      final user = await repository.register(
        name: name,
        email: email,
        password: password,
      );
      state = Authenticated(user);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  /// Dispatches a password reset request for [email].
  Future<void> sendPasswordReset({required String email}) async {
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.sendPasswordReset(email: email);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  /// Terminates the current session and invalidates user-scoped session data.
  Future<void> signOut() async {
    final repository = ref.read(authRepositoryProvider);
    await repository.signOut();
    state = const Unauthenticated();

    // Invalidate user-scoped in-memory providers (theme mode is NOT reset)
    ref.invalidate(readUpdateIdsProvider);
    ref.invalidate(notificationPreferencesProvider);
    ref.invalidate(activityFilterProvider);
  }
}

/// Provider exposing current [AuthState] and [AuthController] methods.
final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
