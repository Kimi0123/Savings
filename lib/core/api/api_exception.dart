/// Structured exception for all HTTP API failures.
library;

/// Thrown when the API client encounters any error — network, timeout,
/// server-side, or parse failure.
///
/// Never contains tokens, passwords, emails, IDs, or invitation codes.
class ApiException implements Exception {
  /// Machine-readable error code from the API error envelope, or a local
  /// synthetic code such as `network_error` or `invalid_response`.
  final String code;

  /// Fixed user-visible message derived by [ApiErrorMapper].
  ///
  /// This is never raw server text; always a string defined in Flutter source.
  final String message;

  /// HTTP status code, or null for network/timeout/parse errors.
  final int? httpStatus;

  /// Opaque request ID from the server envelope, useful for support.
  final String? requestId;

  /// Seconds to wait before retrying, from a `Retry-After` response header.
  final int? retryAfterSeconds;

  /// Creates an [ApiException].
  const ApiException({
    required this.code,
    required this.message,
    this.httpStatus,
    this.requestId,
    this.retryAfterSeconds,
  });

  @override
  String toString() => 'ApiException(code: $code, httpStatus: $httpStatus)';
}
