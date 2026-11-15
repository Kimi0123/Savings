/// HTTP client wrapper for the Broke Travelers REST API.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'api_exception.dart';
import 'id_token_provider.dart';

/// Internal HTTP client for the Broke Travelers API.
///
/// Handles:
/// - Bearer token injection via [IdTokenProvider]
/// - 401 refresh-once retry with forceRefresh
/// - Idempotency-Key header injection
/// - Uniform timeout policy (60s first request, 20s subsequent)
/// - Parsing the error envelope `{ error: { code, message, requestId } }`
/// - Wrapping all transport/format errors as [ApiException]
///
/// Never logs or surfaces tokens, passwords, emails, IDs or invitation codes.
class ApiClient {
  final http.Client _inner;
  final ApiConfig _config;
  final IdTokenProvider _tokenProvider;

  /// Whether the first request via this client has been made.
  bool _isFirstRequest = true;

  /// Injected for testing; production uses the actual Duration values.
  final Duration _firstTimeout;
  final Duration _subsequentTimeout;

  /// Creates an [ApiClient].
  ///
  /// [client] is injectable for tests; pass [http.Client()] in production.
  ApiClient({
    required this._config,
    required this._tokenProvider,
    http.Client? client,
    Duration firstRequestTimeout = const Duration(seconds: 60),
    Duration subsequentRequestTimeout = const Duration(seconds: 20),
  }) : _inner = client ?? http.Client(),
       _firstTimeout = firstRequestTimeout,
       _subsequentTimeout = subsequentRequestTimeout;

  /// Fires a background GET /v1/health to warm a free-tier cold-start.
  ///
  /// Errors are silently swallowed; this call never blocks the caller.
  void warmUp() {
    unawaited(
      _inner
          .get(Uri.parse('${_config.baseUrl}/health'))
          .timeout(const Duration(seconds: 60))
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  /// Closes the underlying HTTP client and frees network resources.
  void close() {
    _inner.close();
  }

  // ── Public request methods ────────────────────────────────────────────────

  /// Performs a GET request to [path] relative to the base URL expecting a JSON object.
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    return _execute(
      (headers) =>
          http.Request('GET', _uri(path, queryParameters))
            ..headers.addAll(headers),
      parseSuccess: _parseMapResponse,
    );
  }

  /// Performs a GET request to [path] relative to the base URL expecting a JSON array.
  Future<List<dynamic>> getList(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    return _execute(
      (headers) =>
          http.Request('GET', _uri(path, queryParameters))
            ..headers.addAll(headers),
      parseSuccess: _parseListResponse,
    );
  }

  /// Performs a GET request expecting a paginated JSON object:
  /// `{ items: [...], nextCursor: string | null, hasMore: bool }`.
  Future<({List<dynamic> items, String? nextCursor, bool hasMore})> getPage(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    return _execute(
      (headers) =>
          http.Request('GET', _uri(path, queryParameters))
            ..headers.addAll(headers),
      parseSuccess: _parsePageResponse,
    );
  }

  /// Performs a POST request to [path] with [body] JSON-encoded.
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
  }) async {
    return _execute((headers) {
      final request = http.Request('POST', _uri(path, null))
        ..headers.addAll(headers)
        ..body = body != null ? jsonEncode(body) : '';
      if (idempotencyKey != null) {
        request.headers['Idempotency-Key'] = idempotencyKey;
      }
      return request;
    }, parseSuccess: _parseMapResponse);
  }

  /// Performs a PATCH request to [path] with [body] JSON-encoded.
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
  }) async {
    return _execute((headers) {
      final request = http.Request('PATCH', _uri(path, null))
        ..headers.addAll(headers)
        ..body = body != null ? jsonEncode(body) : '';
      if (idempotencyKey != null) {
        request.headers['Idempotency-Key'] = idempotencyKey;
      }
      return request;
    }, parseSuccess: _parseMapResponse);
  }

  /// Performs a DELETE request to [path].
  Future<Map<String, dynamic>> delete(
    String path, {
    String? idempotencyKey,
  }) async {
    return _execute((headers) {
      final request = http.Request('DELETE', _uri(path, null))
        ..headers.addAll(headers);
      if (idempotencyKey != null) {
        request.headers['Idempotency-Key'] = idempotencyKey;
      }
      return request;
    }, parseSuccess: _parseMapResponse);
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  Uri _uri(String path, Map<String, String>? queryParameters) {
    final base = Uri.parse('${_config.baseUrl}$path');
    if (queryParameters == null || queryParameters.isEmpty) return base;
    return base.replace(
      queryParameters: {...base.queryParameters, ...queryParameters},
    );
  }

  /// Safely retrieves an ID token from [_tokenProvider], wrapping any error
  /// as an [ApiException] with code `unauthenticated`.
  Future<String?> _getToken({bool forceRefresh = false}) async {
    try {
      return await _tokenProvider.currentIdToken(forceRefresh: forceRefresh);
    } catch (_) {
      throw ApiException(
        code: 'unauthenticated',
        message: _fixedMessageForCode('unauthenticated'),
        httpStatus: 401,
      );
    }
  }

  /// Executes [buildRequest] with the current token; on 401 retries once
  /// with a refreshed token.
  Future<T> _execute<T>(
    http.Request Function(Map<String, String> headers) buildRequest, {
    required T Function(Object? parsed, int statusCode) parseSuccess,
  }) async {
    final token = await _getToken(forceRefresh: false);
    try {
      return await _send(buildRequest, token, parseSuccess: parseSuccess);
    } on ApiException catch (e) {
      if (e.code == 'unauthenticated' && e.httpStatus == 401) {
        // Retry once with a forced token refresh.
        final refreshed = await _getToken(forceRefresh: true);
        return _send(buildRequest, refreshed, parseSuccess: parseSuccess);
      }
      rethrow;
    }
  }

  /// Sends a single request and parses the response.
  Future<T> _send<T>(
    http.Request Function(Map<String, String> headers) buildRequest,
    String? token, {
    required T Function(Object? parsed, int statusCode) parseSuccess,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final timeout = _isFirstRequest ? _firstTimeout : _subsequentTimeout;
    _isFirstRequest = false;

    http.StreamedResponse streamed;
    final String body;
    try {
      final (res, b) = await () async {
        final res = await _inner.send(buildRequest(headers));
        final b = await res.stream.bytesToString();
        return (res, b);
      }().timeout(timeout);
      streamed = res;
      body = b;
    } on TimeoutException {
      throw const ApiException(
        code: 'network_error',
        message: 'The request timed out. Please check your connection.',
      );
    } on SocketException {
      throw const ApiException(
        code: 'network_error',
        message: 'No internet connection. Please check your network settings.',
      );
    } on http.ClientException {
      throw const ApiException(
        code: 'network_error',
        message: 'Could not connect to the server. Please try again.',
      );
    } catch (_) {
      throw const ApiException(
        code: 'network_error',
        message: 'Could not connect to the server. Please try again.',
      );
    }

    return _parseResponse(
      streamed.statusCode,
      streamed.headers,
      body,
      parseSuccess: parseSuccess,
    );
  }

  /// Parses a raw HTTP response into a data object, or throws [ApiException].
  T _parseResponse<T>(
    int statusCode,
    Map<String, String> headers,
    String body, {
    required T Function(Object? parsed, int statusCode) parseSuccess,
  }) {
    // Parse body as JSON regardless of status code.
    Object? parsed;
    try {
      parsed = body.isNotEmpty ? jsonDecode(body) : null;
    } catch (_) {
      // Non-JSON body — treat as opaque failure.
      throw ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
        httpStatus: statusCode,
      );
    }

    if (statusCode >= 200 && statusCode < 300) {
      return parseSuccess(parsed, statusCode);
    }

    // Error response — extract envelope fields.
    String code = 'unknown_error';
    String? requestId;

    if (parsed is Map<String, dynamic>) {
      final error = parsed['error'];
      if (error is Map<String, dynamic>) {
        final c = error['code'];
        if (c is String && c.isNotEmpty) code = c;
        final r = error['requestId'];
        if (r is String) requestId = r;
      }
    }

    int? retryAfterSeconds;
    final retryAfterHeader = headers['retry-after'];
    if (retryAfterHeader != null) {
      retryAfterSeconds = int.tryParse(retryAfterHeader);
    }

    throw ApiException(
      code: code,
      message: _fixedMessageForCode(code),
      httpStatus: statusCode,
      requestId: requestId,
      retryAfterSeconds: retryAfterSeconds,
    );
  }

  static Map<String, dynamic> _parseMapResponse(
    Object? parsed,
    int statusCode,
  ) {
    if (parsed is Map<String, dynamic>) return parsed;
    if (parsed == null) return const {};
    throw ApiException(
      code: 'invalid_response',
      message: 'Received an unexpected response from the server.',
      httpStatus: statusCode,
    );
  }

  static List<dynamic> _parseListResponse(Object? parsed, int statusCode) {
    if (parsed is List) return parsed;
    if (parsed == null) return const [];
    throw ApiException(
      code: 'invalid_response',
      message: 'Received an unexpected response from the server.',
      httpStatus: statusCode,
    );
  }

  static ({List<dynamic> items, String? nextCursor, bool hasMore})
  _parsePageResponse(Object? parsed, int statusCode) {
    if (parsed is! Map<String, dynamic>) {
      throw ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
        httpStatus: statusCode,
      );
    }
    final rawItems = parsed['items'];
    if (rawItems is! List) {
      throw ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
        httpStatus: statusCode,
      );
    }
    final nextCursor = parsed['nextCursor'];
    if (nextCursor != null && nextCursor is! String) {
      throw ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
        httpStatus: statusCode,
      );
    }
    final hasMore = parsed['hasMore'];
    if (hasMore is! bool) {
      throw ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
        httpStatus: statusCode,
      );
    }
    return (
      items: rawItems as List<dynamic>,
      nextCursor: nextCursor as String?,
      hasMore: hasMore,
    );
  }

  /// Returns a safe, fixed user-facing message for a given API error code.
  ///
  /// Messages are defined here (never taken from server text) so the UI always
  /// shows a consistent, non-leaking message.
  static String _fixedMessageForCode(String code) {
    return switch (code) {
      'network_error' => 'Could not connect to the server. Please try again.',
      'unauthenticated' => 'Authentication required.',
      'user_not_provisioned' =>
        'User record not provisioned; session creation required.',
      'invalid_token_claims' => 'Token missing required claims (email).',
      'group_not_found' => 'Group not found or access denied.',
      'member_not_found' => 'Member not found.',
      'forbidden' => 'You do not have permission to perform this action.',
      'email_not_verified' =>
        'Please verify your email address before joining or creating a group.',
      'group_creation_failed' => 'Unable to create group for this user.',
      'invalid_group_settings' => 'Group name or due day failed validation.',
      'cannot_remove_owner' => 'The group owner cannot be removed.',
      'member_has_pending_payments' =>
        'Cannot remove member with pending payments.',
      'cannot_remove_last_treasurer' =>
        "Cannot remove the group's only treasurer.",
      'insufficient_balance' =>
        'Insufficient verified balance to record transaction.',
      'idempotency_conflict' =>
        'Conflicting request payload for this idempotency key.',
      'idempotency_key_required' =>
        'Idempotency-Key header is required for this operation.',
      'invalid_idempotency_key' =>
        'Idempotency-Key must be 8 to 100 characters of [A-Za-z0-9_-].',
      'report_range_invalid' =>
        "Requested report period is outside the group's history.",
      'invalid_credentials' => 'Invalid email or password.',
      'email_already_in_use' => 'An account already exists with this email.',
      'weak_password' => 'Password must be at least 8 characters.',
      'invalid_invitation_code' => 'Invitation code is invalid or expired.',
      'already_in_group' => 'You are already a member of this group.',
      'too_many_attempts' => 'Too many attempts; please try again later.',
      'invitation_not_revocable' =>
        'Cannot revoke an invitation that is already accepted, expired, or revoked.',
      'not_obligated' => 'You are not obligated for this period.',
      'period_not_open' => 'This period is not open for submission.',
      'period_not_found' => 'Contribution period not found.',
      'already_submitted' =>
        'A payment has already been submitted for this period.',
      'duplicate_reference' =>
        'This reference has already been used for another payment.',
      'invalid_payment_input' => 'Please check the form for errors.',
      'submission_not_found' => 'Payment not found.',
      'already_reviewed' => 'This payment has already been reviewed.',
      'cannot_review_own_payment' =>
        'You cannot verify your own payment when another treasurer exists.',
      'invalid_review_input' =>
        'Review rejection reason or note failed validation.',
      'invalid_transaction_input' => 'Please check transaction details.',
      'transaction_not_found' => 'Transaction not found.',
      'transaction_not_reversible' => 'This transaction cannot be reversed.',
      'transaction_already_reversed' =>
        'This transaction has already been reversed.',
      'invalid_approval_input' => 'Approval input failed validation.',
      'not_enough_members' => 'Group needs at least two members for approvals.',
      'approval_not_found' => 'Approval request not found.',
      'approval_not_open' => 'Approval request is closed or expired.',
      'approval_not_approved' => 'Request has not reached approval threshold.',
      'already_voted' => 'You have already voted on this request.',
      'not_eligible_to_vote' => 'You are not eligible to vote on this request.',
      'cannot_vote_on_own_request' => 'You cannot vote on your own request.',
      'approval_already_executed' =>
        'This approval request has already been recorded.',
      'cannot_execute_own_request' =>
        'You cannot execute your own request when another treasurer exists.',
      'invalid_statement_date' => 'Statement date is invalid or in the future.',
      'invalid_reconciliation_input' =>
        'Please check the statement date and balance.',
      'reconciliation_already_recorded' =>
        'A reconciliation has already been recorded for this statement date.',
      'invalid_cursor' => 'Pagination cursor is invalid or malformed.',
      'invalid_request' => 'The request was invalid. Please try again.',
      _ => 'An unexpected error occurred. Please try again.',
    };
  }
}
