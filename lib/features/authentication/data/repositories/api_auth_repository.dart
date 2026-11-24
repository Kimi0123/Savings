/// API-backed authentication repository.
///
/// Mock data; replaced by an API-backed repository later (this IS that replacement).
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_exception.dart';
import '../../domain/auth_exception.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../auth_gateway.dart';

/// Implements [AuthRepository] backed by Firebase Auth (via [AuthGateway])
/// and the Broke Travelers REST API (via [ApiClient]).
///
/// Sign-in / register flow:
///   1. Authenticate with Firebase via [AuthGateway].
///   2. POST /v1/session to provision the user record and fetch group membership.
///
/// Session restore:
///   1. Query Firebase identity via [AuthGateway.currentIdentity].
///   2. If present, POST /v1/session.
///
/// Never logs tokens, passwords, emails, IDs or invitation codes.
class ApiAuthRepository implements AuthRepository {
  final AuthGateway _gateway;
  final ApiClient _client;

  /// Creates an [ApiAuthRepository].
  ApiAuthRepository({required this._gateway, required this._client});

  @override
  Future<AuthUser?> restoreSession() async {
    final GatewayIdentity? identity;
    try {
      identity = await _gateway.currentIdentity();
    } catch (e) {
      // Gateway error means unauthenticated — not a crash.
      return null;
    }
    if (identity == null) return null;
    try {
      return await _postSession(identity.displayName ?? '');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AuthUser> refreshCurrentUser() async {
    final GatewayIdentity? identity;
    try {
      identity = await _gateway.currentIdentity();
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
    if (identity == null) throw const AuthException(AuthErrorCode.unknown);
    return _postSession(identity.displayName ?? '');
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _gateway.signInWithEmail(email: email, password: password);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    final GatewayIdentity? identity;
    try {
      identity = await _gateway.currentIdentity();
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    return _postSession(identity?.displayName ?? '');
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    try {
      await _gateway.signInWithGoogle();
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    final GatewayIdentity? identity;
    try {
      identity = await _gateway.currentIdentity();
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    return _postSession(identity?.displayName ?? '');
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      await _gateway.registerWithEmail(
        name: name,
        email: email,
        password: password,
      );
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    return _postSession(name);
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    // Completes normally regardless of account existence — no enumeration.
    try {
      await _gateway.sendPasswordReset(email: email);
    } catch (_) {
      // Swallow all errors to prevent account enumeration.
    }
  }

  @override
  Future<void> resendVerificationEmail() async {
    try {
      await _gateway.sendEmailVerification();
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<AuthUser> completeEmailVerification() async {
    final GatewayIdentity? initialIdentity;
    try {
      initialIdentity = await _gateway.currentIdentity();
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
    if (initialIdentity == null) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    final bool isVerified;
    try {
      isVerified = await _gateway.reloadAndRefreshVerification();
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    if (!isVerified) {
      throw const AuthException(AuthErrorCode.emailNotVerified);
    }

    final GatewayIdentity? refreshedIdentity;
    try {
      refreshedIdentity = await _gateway.currentIdentity();
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    return _postSession(
      refreshedIdentity?.displayName ?? initialIdentity.displayName ?? '',
    );
  }

  @override
  Future<void> signOut() async {
    try {
      await _gateway.signOut();
    } catch (_) {
      // Best-effort sign out.
    }
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  /// POSTs /v1/session and maps the response to an [AuthUser].
  ///
  /// Signs out and throws [AuthException] on 401, malformed session body,
  /// or other server errors.
  Future<AuthUser> _postSession(String displayName) async {
    final Map<String, dynamic> body;
    try {
      body = await _client.post('/session', body: {'displayName': displayName});
    } on ApiException catch (e) {
      if (e.httpStatus == 403 && e.code == 'email_not_verified') {
        throw const AuthException(AuthErrorCode.emailNotVerified);
      }
      if (e.httpStatus == 401) {
        await _gateway.signOut();
        throw const AuthException(AuthErrorCode.invalidCredentials);
      }
      if (e.code == 'network_error') {
        throw const AuthException(AuthErrorCode.network);
      }
      await _gateway.signOut();
      throw const AuthException(AuthErrorCode.unknown);
    }

    final user = _mapSessionResponse(body);
    if (user == null) {
      await _gateway.signOut();
      throw const AuthException(AuthErrorCode.unknown);
    }
    return user;
  }

  /// Maps the POST /v1/session response body to an [AuthUser].
  ///
  /// Returns null if required fields are missing.
  AuthUser? _mapSessionResponse(Map<String, dynamic> body) {
    final user = body['user'];
    if (user is! Map<String, dynamic>) return null;

    final id = user['id'];
    final name = user['name'];
    final email = user['email'];
    if (id is! String || name is! String || email is! String) return null;

    final groups = body['groups'];
    String? groupId;
    if (groups is List && groups.isNotEmpty) {
      final first = groups.first;
      if (first is Map<String, dynamic>) {
        final gid = first['id'];
        if (gid is String) groupId = gid;
      }
    }

    return AuthUser(id: id, name: name, email: email, groupId: groupId);
  }
}
