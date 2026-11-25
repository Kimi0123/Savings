/// Placeholder [AuthGateway] thrown when API is enabled without a real gateway.
library;

import '../../domain/auth_exception.dart';
import '../auth_gateway.dart';

/// Placeholder thrown when API is enabled but no Firebase gateway has been
/// registered (Firebase arrives in Phase 5.8b).
///
/// Every method throws [AuthException(AuthErrorCode.unknown)] with a fixed
/// error that does NOT leak internal details.
class UnimplementedAuthGateway implements AuthGateway {
  /// Creates an [UnimplementedAuthGateway].
  const UnimplementedAuthGateway();

  static Never _notImplemented() {
    throw const AuthException(AuthErrorCode.unknown);
  }

  @override
  Future<GatewayIdentity?> currentIdentity() async => _notImplemented();

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async =>
      _notImplemented();

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async => _notImplemented();

  @override
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async => _notImplemented();

  @override
  Future<void> sendPasswordReset({required String email}) async =>
      _notImplemented();

  @override
  Future<void> sendEmailVerification() async => _notImplemented();

  @override
  Future<bool> reloadAndRefreshVerification() async => _notImplemented();

  @override
  Future<void> signInWithGoogle() async => _notImplemented();

  @override
  Future<void> signOut() async => _notImplemented();
}
