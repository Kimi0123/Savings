/// Firebase Auth and Google Sign-In implementation of [AuthGateway].
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth_exception.dart';
import 'auth_gateway.dart';

/// Pure top-level function mapping Firebase Auth error codes to [AuthErrorCode].
AuthErrorCode mapFirebaseAuthExceptionCode(String code) {
  switch (code) {
    case 'invalid-credential':
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-email':
    case 'user-disabled':
      return AuthErrorCode.invalidCredentials;
    case 'email-already-in-use':
      return AuthErrorCode.emailAlreadyInUse;
    case 'weak-password':
      return AuthErrorCode.weakPassword;
    case 'network-request-failed':
      return AuthErrorCode.network;
    case 'too-many-requests':
      return AuthErrorCode.tooManyRequests;
    default:
      return AuthErrorCode.unknown;
  }
}

/// Concrete [AuthGateway] backed by Firebase Auth and Google Sign-In.
///
/// Wraps [FirebaseAuth] and [GoogleSignIn] to decouple the application and API
/// layer from Firebase-specific types and exceptions.
///
/// Never logs tokens, credentials, passwords, emails, or IDs.
class FirebaseAuthGateway implements AuthGateway {
  final FirebaseAuth? _injectedAuth;
  final GoogleSignIn? _injectedGoogle;
  final String _serverClientId;
  bool _googleSignInInitialized = false;

  /// Creates a [FirebaseAuthGateway].
  ///
  /// Injects [firebaseAuth] and [googleSignIn] for unit tests, defaulting to
  /// their singleton `.instance` properties when omitted.
  ///
  /// [serverClientId] defaults to `--dart-define=GOOGLE_SERVER_CLIENT_ID`.
  FirebaseAuthGateway({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    String? serverClientId,
  }) : _injectedAuth = firebaseAuth,
       _injectedGoogle = googleSignIn,
       _serverClientId =
           serverClientId ??
           const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;
  GoogleSignIn get _google => _injectedGoogle ?? GoogleSignIn.instance;

  @override
  Future<GatewayIdentity?> currentIdentity() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      return GatewayIdentity(
        uid: user.uid,
        displayName: user.displayName,
        email: user.email,
        emailVerified: user.emailVerified,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      return await user.getIdToken(forceRefresh);
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseAuthExceptionCode(e.code));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(name);
        try {
          await user.sendEmailVerification();
        } catch (_) {
          // Swallow verification dispatch failure per contract
        }
      }
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseAuthExceptionCode(e.code));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (_) {
      // Swallowed to prevent account enumeration
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException(AuthErrorCode.unknown);
      }
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseAuthExceptionCode(e.code));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<bool> reloadAndRefreshVerification() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException(AuthErrorCode.unknown);
      }
      await user.reload();
      await user.getIdToken(true);
      return user.emailVerified;
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseAuthExceptionCode(e.code));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    final clientId = _serverClientId.trim();
    if (clientId.isEmpty) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    final GoogleSignInAccount account;
    try {
      if (!_googleSignInInitialized) {
        await _google.initialize(serverClientId: clientId);
        _googleSignInInitialized = true;
      }
      account = await _google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthException(AuthErrorCode.cancelled);
      }
      throw const AuthException(AuthErrorCode.unknown);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }

    final String? idToken;
    try {
      idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(AuthErrorCode.unknown);
      }
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException(AuthErrorCode.unknown);
    }

    try {
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseAuthExceptionCode(e.code));
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {
      // Best-effort
    }
    try {
      await _google.signOut();
    } catch (_) {
      // Best-effort
    }
  }
}
