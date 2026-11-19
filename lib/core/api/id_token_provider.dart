/// Contract for retrieving the current user's Firebase ID token.
library;

/// Provides access to the current Firebase identity token.
///
/// Abstracted so the API client is decoupled from Firebase directly;
/// the concrete implementation arrives in Phase 5.8b.
abstract interface class IdTokenProvider {
  /// Returns the current Firebase ID token, or null if the user is not
  /// signed in.
  ///
  /// Pass [forceRefresh] = true to force a token refresh from Firebase,
  /// bypassing the cached copy. Use this after receiving a 401 response.
  Future<String?> currentIdToken({bool forceRefresh = false});
}
