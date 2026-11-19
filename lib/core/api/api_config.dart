/// API configuration derived from compile-time environment variables.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Holds the resolved API base URL for this build.
///
/// Supply `--dart-define=API_BASE_URL=https://api.example.com` at build time.
/// An empty or absent value means "API disabled; use mocks".
class ApiConfig {
  /// The base URL for the REST API, e.g. `https://api.example.com/v1`.
  ///
  /// Trailing slashes are removed. Empty string means API is disabled.
  final String baseUrl;

  const ApiConfig._(this.baseUrl);

  /// Resolves the base URL from compile-time environment variables.
  ///
  /// Strips trailing slashes and appends `/v1` path prefix if absent.
  factory ApiConfig.fromEnvironment() {
    var raw = const String.fromEnvironment('API_BASE_URL', defaultValue: '');
    raw = raw.trim();
    while (raw.endsWith('/')) {
      raw = raw.substring(0, raw.length - 1);
    }
    if (raw.isNotEmpty && !raw.endsWith('/v1')) {
      raw = '$raw/v1';
    }
    return ApiConfig._(raw);
  }

  /// Creates an [ApiConfig] with [baseUrl] for use in tests.
  ///
  /// Applies the same trailing-slash normalization as [fromEnvironment].
  factory ApiConfig.forTest(String baseUrl) {
    var raw = baseUrl.trim();
    while (raw.endsWith('/')) {
      raw = raw.substring(0, raw.length - 1);
    }
    return ApiConfig._(raw);
  }

  /// Whether the API is enabled for this build.
  bool get isEnabled => baseUrl.isNotEmpty;
}

/// Singleton [ApiConfig] resolved at startup.
final _config = ApiConfig.fromEnvironment();

/// Provides the resolved [ApiConfig].
final apiConfigProvider = Provider<ApiConfig>((ref) => _config);

/// True when the API is enabled (i.e. `API_BASE_URL` was supplied at build time).
final apiEnabledProvider = Provider<bool>((ref) {
  return ref.watch(apiConfigProvider).isEnabled;
});
