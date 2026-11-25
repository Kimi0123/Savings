/// Riverpod providers for authentication state management.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_config.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../data/auth_gateway.dart';
import '../../data/repositories/api_auth_repository.dart';
import '../../data/repositories/mock_auth_repository.dart';
import '../../data/repositories/unimplemented_auth_gateway.dart';
import '../../domain/auth_exception.dart';
import '../../domain/entities/auth_state.dart';
import '../../domain/repositories/auth_repository.dart';

/// Provides the [AuthGateway] implementation.
///
/// Defaults to [UnimplementedAuthGateway]. Overridden with [FirebaseAuthGateway]
/// in `main.dart` when running with API enabled.
final authGatewayProvider = Provider<AuthGateway>((ref) {
  return const UnimplementedAuthGateway();
});

/// Shared [ApiClient] instance across all API repositories.
///
/// Disposes the underlying client when the provider is disposed.
final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(apiConfigProvider);
  final gateway = ref.watch(authGatewayProvider);
  final client = ApiClient(config: config, tokenProvider: gateway);
  ref.onDispose(client.close);
  return client;
});

/// Direct provider for the API-backed [AuthRepository].
final apiAuthRepositoryProvider = Provider<AuthRepository>((ref) {
  return ApiAuthRepository(
    gateway: ref.watch(authGatewayProvider),
    client: ref.watch(apiClientProvider),
  );
});

/// Exposes the active [AuthRepository] instance.
///
/// Chooses the API-backed implementation when [apiEnabledProvider] is true;
/// otherwise falls back to the in-memory mock. The default build (no
/// `--dart-define=API_BASE_URL=...`) uses mocks exactly as before.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiEnabled = ref.watch(apiEnabledProvider);
  if (apiEnabled) {
    return ref.watch(apiAuthRepositoryProvider);
  }
  return MockAuthRepository(store: ref.watch(mockGroupStoreProvider));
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

  /// Attempts to sign in using Google Sign-In.
  ///
  /// Updates state to [Authenticated] on success; rethrows [AuthException] on failure.
  Future<void> signInWithGoogle() async {
    final repository = ref.read(authRepositoryProvider);
    try {
      final user = await repository.signInWithGoogle();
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

  /// Requests a fresh verification email.
  Future<void> resendVerificationEmail() async {
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.resendVerificationEmail();
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  /// Reloads verification status and finalizes authentication.
  ///
  /// On success, transitions state to [Authenticated].
  Future<void> completeEmailVerification() async {
    final repository = ref.read(authRepositoryProvider);
    try {
      final user = await repository.completeEmailVerification();
      state = Authenticated(user);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  /// Terminates the current session.
  Future<void> signOut() async {
    final repository = ref.read(authRepositoryProvider);
    await repository.signOut();
    state = const Unauthenticated();
  }

  /// Reloads authenticated session data after a membership change.
  Future<void> refreshUser() async {
    if (state is! Authenticated) return;
    final user = await ref.read(authRepositoryProvider).refreshCurrentUser();
    state = Authenticated(user);
  }
}

/// Provider exposing current [AuthState] and [AuthController] methods.
final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Provider exposing the authenticated user's ID, or null if unauthenticated.
final currentUserIdProvider = Provider<String?>((ref) {
  final authState = ref.watch(authControllerProvider);
  return switch (authState) {
    Authenticated(:final user) => user.id,
    _ => null,
  };
});

/// Provider exposing the authenticated user's active group ID, or null if unauthenticated or without group.
final currentGroupIdProvider = Provider<String?>((ref) {
  final authState = ref.watch(authControllerProvider);
  return switch (authState) {
    Authenticated(:final user) => user.groupId,
    _ => null,
  };
});

/// Returns the non-null group ID for the active session, or throws [GroupAccessException].
String requireGroupId(Ref ref) {
  final groupId = ref.watch(currentGroupIdProvider);
  if (groupId == null || groupId.isEmpty) {
    throw const GroupAccessException();
  }
  return groupId;
}
