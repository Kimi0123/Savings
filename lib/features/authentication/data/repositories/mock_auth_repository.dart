/// In-memory mock authentication repository implementation.
///
/// Mock data; replaced by an API-backed repository later.
library;

import '../../../../core/mock/mock_auth_data.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../domain/auth_exception.dart';
import '../../domain/auth_validators.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

class _MockCredential {
  final AuthUser user;
  final String _password;

  const _MockCredential(this.user, this._password);

  bool matchesPassword(String input) => _password == input;

  @override
  String toString() => 'Credential(email: ${user.email})';
}

/// In-memory mock authentication repository for development and testing.
///
/// Mock data; replaced by an API-backed repository later.
class MockAuthRepository implements AuthRepository {
  /// Artificial delay simulated on operations.
  final Duration latency;

  /// Optional initial user to restore on session restoration.
  final AuthUser? restoredUser;
  final MockGroupStore store;

  final Map<String, _MockCredential> _credentials = {};
  AuthUser? _currentUser;
  int _userCounter = 0;

  /// Creates a [MockAuthRepository].
  MockAuthRepository({
    this.latency = const Duration(milliseconds: 600),
    this.restoredUser,
    MockGroupStore? store,
  }) : store = store ?? MockGroupStore() {
    // Seed default demo user
    const demoUser = AuthUser(
      id: MockAuthData.demoUserId,
      name: MockAuthData.demoUserName,
      email: MockAuthData.demoUserEmail,
      groupId: MockAuthData.demoUserGroupId,
    );
    _credentials[_normalizeEmail(demoUser.email)] = const _MockCredential(
      demoUser,
      MockAuthData.demoUserPassword,
    );

    if (restoredUser != null) {
      _currentUser = restoredUser;
    }
  }

  static String _normalizeEmail(String email) => email.trim().toLowerCase();

  AuthUser _withMembership(AuthUser user) => user.copyWith(
    groupId: store.membershipByUserId[user.id],
    clearGroupId: !store.membershipByUserId.containsKey(user.id),
  );

  Future<void> _simulateLatency() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  @override
  Future<AuthUser?> restoreSession() async {
    await _simulateLatency();
    final user = _currentUser ?? restoredUser;
    return user == null ? null : _withMembership(user);
  }

  @override
  Future<AuthUser> refreshCurrentUser() async {
    await _simulateLatency();
    final user = _currentUser;
    if (user == null) throw const AuthException(AuthErrorCode.unknown);
    return _withMembership(user);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    await _simulateLatency();
    final normalized = _normalizeEmail(email);
    final credential = _credentials[normalized];

    // Uniform latency and identical error code for both unknown email and wrong password
    if (credential == null || !credential.matchesPassword(password)) {
      throw const AuthException(AuthErrorCode.invalidCredentials);
    }

    _currentUser = credential.user;
    return _withMembership(credential.user);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    await _simulateLatency();
    const demoUser = AuthUser(
      id: MockAuthData.demoUserId,
      name: MockAuthData.demoUserName,
      email: MockAuthData.demoUserEmail,
      groupId: MockAuthData.demoUserGroupId,
    );
    _currentUser = demoUser;
    return _withMembership(demoUser);
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _simulateLatency();

    final passwordError = validateNewPassword(password);
    if (passwordError != null) {
      throw const AuthException(AuthErrorCode.weakPassword);
    }

    final normalized = _normalizeEmail(email);
    if (_credentials.containsKey(normalized)) {
      throw const AuthException(AuthErrorCode.emailAlreadyInUse);
    }

    _userCounter++;
    final newUser = AuthUser(
      id: 'u-$_userCounter',
      name: name.trim(),
      email: normalized,
      groupId: null,
    );

    _credentials[normalized] = _MockCredential(newUser, password);

    _currentUser = newUser;
    return _withMembership(newUser);
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    await _simulateLatency();
    // Completes normally for any email to prevent account enumeration
  }

  @override
  Future<void> resendVerificationEmail() async {
    await _simulateLatency();
    // No-op in mock repository
  }

  @override
  Future<AuthUser> completeEmailVerification() async {
    await _simulateLatency();
    const demoUser = AuthUser(
      id: MockAuthData.demoUserId,
      name: MockAuthData.demoUserName,
      email: MockAuthData.demoUserEmail,
      groupId: MockAuthData.demoUserGroupId,
    );
    _currentUser = demoUser;
    return _withMembership(demoUser);
  }

  @override
  Future<void> signOut() async {
    await _simulateLatency();
    _currentUser = null;
  }
}
