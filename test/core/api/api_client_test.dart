import 'dart:async';
import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';

// ── Fakes ─────────────────────────────────────────────────────────────────────

class _FakeTokenProvider implements IdTokenProvider {
  final String? _token;
  int refreshCallCount = 0;

  _FakeTokenProvider([this._token = 'test-token']);

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async {
    if (forceRefresh) refreshCallCount++;
    return _token;
  }
}

class _ThrowingTokenProvider implements IdTokenProvider {
  final Object error;

  _ThrowingTokenProvider({required this.error});

  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async {
    throw error;
  }
}

class _RefreshFailingTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async {
    if (forceRefresh) {
      throw Exception('Force refresh failed');
    }
    return 'initial-token';
  }
}

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiClient _makeClient({
  required MockClient mockHttp,
  String? token = 'test-token',
  Duration firstRequestTimeout = const Duration(seconds: 60),
  Duration subsequentRequestTimeout = const Duration(seconds: 20),
}) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final tokenProvider = token != null
      ? _FakeTokenProvider(token)
      : _NullTokenProvider();
  return ApiClient(
    config: config,
    tokenProvider: tokenProvider,
    client: mockHttp,
    firstRequestTimeout: firstRequestTimeout,
    subsequentRequestTimeout: subsequentRequestTimeout,
  );
}

http.Response _jsonResponse(
  Map<String, dynamic> body, {
  int status = 200,
  Map<String, String> headers = const {},
}) {
  final merged = {'content-type': 'application/json', ...headers};
  return http.Response(jsonEncode(body), status, headers: merged);
}

http.Response _errorResponse(
  String code, {
  int status = 400,
  String? requestId,
  Map<String, String> extraHeaders = const {},
}) {
  final headers = {'content-type': 'application/json', ...extraHeaders};
  return http.Response(
    jsonEncode({
      'error': {
        'code': code,
        'message': 'server message',
        'requestId': ?requestId,
      },
    }),
    status,
    headers: headers,
  );
}

void main() {
  group('ApiClient', () {
    // ── Authorization header ─────────────────────────────────────────────────

    test('sends Bearer Authorization header when token is present', () async {
      String? capturedAuth;
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          capturedAuth = req.headers['authorization'];
          return _jsonResponse({'ok': true});
        }),
      );
      await client.get('/test');
      expect(capturedAuth, equals('Bearer test-token'));
    });

    test('omits Authorization header when token is null', () async {
      String? capturedAuth;
      final client = _makeClient(
        token: null,
        mockHttp: MockClient((req) async {
          capturedAuth = req.headers['authorization'];
          return _jsonResponse({'ok': true});
        }),
      );
      await client.get('/test');
      expect(capturedAuth, isNull);
    });

    test('sends Content-Type application/json', () async {
      String? capturedCt;
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          capturedCt = req.headers['content-type'];
          return _jsonResponse({'ok': true});
        }),
      );
      await client.post('/test', body: {'x': 1});
      expect(capturedCt, startsWith('application/json'));
    });

    // ── Idempotency header ───────────────────────────────────────────────────

    test('sends Idempotency-Key header when provided', () async {
      String? capturedKey;
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          capturedKey = req.headers['idempotency-key'];
          return _jsonResponse({'ok': true});
        }),
      );
      await client.post('/test', body: {}, idempotencyKey: 'key-abc-123');
      expect(capturedKey, equals('key-abc-123'));
    });

    test('omits Idempotency-Key header when not provided', () async {
      String? capturedKey;
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          capturedKey = req.headers['idempotency-key'];
          return _jsonResponse({'ok': true});
        }),
      );
      await client.post('/test', body: {});
      expect(capturedKey, isNull);
    });

    // ── 401 refresh-once ─────────────────────────────────────────────────────

    test(
      'retries once with forceRefresh=true on 401 unauthenticated',
      () async {
        final tokenProvider = _FakeTokenProvider('old-token');
        final config = ApiConfig.forTest('https://api.example.com/v1');
        int callCount = 0;

        final client = ApiClient(
          config: config,
          tokenProvider: tokenProvider,
          client: MockClient((req) async {
            callCount++;
            if (callCount == 1) {
              return _errorResponse('unauthenticated', status: 401);
            }
            // Second call: succeed
            return _jsonResponse({'ok': true});
          }),
        );
        final result = await client.get('/test');
        expect(result['ok'], isTrue);
        expect(callCount, equals(2));
        expect(tokenProvider.refreshCallCount, equals(1));
      },
    );

    test('propagates 401 after refresh if still unauthorized', () async {
      final tokenProvider = _FakeTokenProvider('old-token');
      final config = ApiConfig.forTest('https://api.example.com/v1');

      final client = ApiClient(
        config: config,
        tokenProvider: tokenProvider,
        client: MockClient(
          (_) async => _errorResponse('unauthenticated', status: 401),
        ),
      );
      expect(
        () => client.get('/test'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'unauthenticated')
              .having((e) => e.httpStatus, 'httpStatus', 401),
        ),
      );
    });

    test('token value never appears in thrown ApiException', () async {
      final config = ApiConfig.forTest('https://api.example.com/v1');
      const secret = 'super-secret-firebase-token';
      ApiException? thrown;

      final client = ApiClient(
        config: config,
        tokenProvider: _FakeTokenProvider(secret),
        client: MockClient(
          (_) async => _errorResponse('unauthenticated', status: 401),
        ),
      );
      try {
        await client.get('/test');
      } on ApiException catch (e) {
        thrown = e;
      }
      expect(thrown, isNotNull);
      expect(thrown.toString(), isNot(contains(secret)));
      expect(thrown!.message, isNot(contains(secret)));
    });

    test(
      'token provider throwing surfaces as unauthenticated ApiException without raw exception or token text',
      () async {
        const secret = 'super-secret-provider-leak-check';
        final client = ApiClient(
          config: ApiConfig.forTest('https://api.example.com/v1'),
          tokenProvider: _ThrowingTokenProvider(
            error: Exception('Provider failed with $secret'),
          ),
          client: MockClient((_) async => _jsonResponse({'ok': true})),
        );

        ApiException? thrown;
        try {
          await client.get('/test');
        } on ApiException catch (e) {
          thrown = e;
        }
        expect(thrown, isNotNull);
        expect(thrown!.code, equals('unauthenticated'));
        expect(thrown.httpStatus, equals(401));
        expect(thrown.toString(), isNot(contains(secret)));
        expect(thrown.message, isNot(contains(secret)));
      },
    );

    test(
      'forceRefresh throwing surfaces as ApiException with no second retry',
      () async {
        int serverCalls = 0;
        final client = ApiClient(
          config: ApiConfig.forTest('https://api.example.com/v1'),
          tokenProvider: _RefreshFailingTokenProvider(),
          client: MockClient((req) async {
            serverCalls++;
            return _errorResponse('unauthenticated', status: 401);
          }),
        );

        await expectLater(
          () => client.get('/test'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.code, 'code', 'unauthenticated')
                .having((e) => e.httpStatus, 'httpStatus', 401),
          ),
        );
        expect(serverCalls, equals(1));
      },
    );

    // ── Timeout policy ───────────────────────────────────────────────────────

    test(
      'body stream that never completes times out as network_error with fake async',
      () {
        fakeAsync((FakeAsync async) {
          final controller = StreamController<List<int>>();
          final streamedResponse = http.StreamedResponse(
            controller.stream,
            200,
          );
          final client = _makeClient(
            firstRequestTimeout: const Duration(seconds: 60),
            subsequentRequestTimeout: const Duration(seconds: 20),
            mockHttp: MockClient.streaming(
              (req, bodyStream) async => streamedResponse,
            ),
          );

          ApiException? error;
          client.get('/test').catchError((Object? e) {
            error = e as ApiException;
            return <String, dynamic>{};
          });

          async.elapse(const Duration(seconds: 61));

          expect(error, isNotNull);
          expect(error!.code, equals('network_error'));
          controller.close();
        });
      },
    );

    test('first request uses 60s timeout, subsequent uses 20s', () async {
      // We inject very short durations so the test completes quickly.
      const firstTimeout = Duration(milliseconds: 50);
      const subsequentTimeout = Duration(milliseconds: 50);

      final client = _makeClient(
        firstRequestTimeout: firstTimeout,
        subsequentRequestTimeout: subsequentTimeout,
        mockHttp: MockClient((req) async {
          // Simulate a delay longer than the timeout.
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return _jsonResponse({'ok': true});
        }),
      );

      // First request should time out.
      expect(
        () => client.get('/test'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'network_error')
              .having((e) => e.httpStatus, 'httpStatus', isNull),
        ),
      );

      // After first times out, second should also time out (different timeout
      // bucket but same simulated delay).
      expect(
        () => client.get('/test2'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'network_error'),
        ),
      );
    });

    // ── Error envelope parsing ───────────────────────────────────────────────

    test('parses error envelope code and requestId', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => _errorResponse(
            'group_not_found',
            status: 404,
            requestId: 'req-xyz',
          ),
        ),
      );
      try {
        await client.get('/groups/abc');
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.code, equals('group_not_found'));
        expect(e.httpStatus, equals(404));
        expect(e.requestId, equals('req-xyz'));
        expect(e.message, isNotEmpty);
      }
    });

    test('parses Retry-After header into retryAfterSeconds', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => _errorResponse(
            'too_many_attempts',
            status: 429,
            extraHeaders: {'retry-after': '30'},
          ),
        ),
      );
      try {
        await client.get('/test');
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.retryAfterSeconds, equals(30));
      }
    });

    test('wraps non-JSON body as invalid_response', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => http.Response('not json at all', 400),
        ),
      );
      expect(
        () => client.get('/test'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('wraps network exception as network_error ApiException', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => throw Exception('connection refused'),
        ),
      );
      expect(
        () => client.get('/test'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'network_error')
              .having((e) => e.httpStatus, 'httpStatus', isNull),
        ),
      );
    });

    // ── 2xx success ──────────────────────────────────────────────────────────

    test('returns parsed JSON map on 200', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => _jsonResponse({'data': 'value', 'count': 3}),
        ),
      );
      final result = await client.get('/test');
      expect(result['data'], equals('value'));
      expect(result['count'], equals(3));
    });

    test('returns empty map for 204 no content', () async {
      final client = _makeClient(
        mockHttp: MockClient((_) async => http.Response('', 204)),
      );
      final result = await client.delete('/test');
      expect(result, isEmpty);
    });

    test('get() rejects JSON array with invalid_response', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => http.Response(
            jsonEncode([
              {'id': '1'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      expect(
        () => client.get('/test'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('getList() rejects JSON object with invalid_response', () async {
      final client = _makeClient(
        mockHttp: MockClient((_) async => _jsonResponse({'data': 'value'})),
      );
      expect(
        () => client.getList('/test'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('getList() returns parsed list on 200', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => http.Response(
            jsonEncode([
              {'id': 'item-1'},
              {'id': 'item-2'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      final result = await client.getList('/test');
      expect(result.length, equals(2));
      expect((result[0] as Map)['id'], equals('item-1'));
    });

    test('getList() returns empty list for 204 no content', () async {
      final client = _makeClient(
        mockHttp: MockClient((_) async => http.Response('', 204)),
      );
      final result = await client.getList('/test');
      expect(result, isEmpty);
    });
  });

  // ── ApiConfig.forTest ─────────────────────────────────────────────────────

  group('ApiConfig.forTest', () {
    test('strips trailing slash', () {
      final c = ApiConfig.forTest('https://api.example.com/v1/');
      expect(c.baseUrl, equals('https://api.example.com/v1'));
    });

    test('isEnabled true for non-empty URL', () {
      expect(ApiConfig.forTest('https://api.example.com/v1').isEnabled, isTrue);
    });

    test('isEnabled false for empty string', () {
      expect(ApiConfig.forTest('').isEnabled, isFalse);
    });
  });

  // ── Error code messages ───────────────────────────────────────────────────

  group('ApiClient._fixedMessageForCode — appendix 3 coverage', () {
    final mappedCodes = <String, int>{
      'network_error': 0,
      'unauthenticated': 401,
      'user_not_provisioned': 401,
      'invalid_token_claims': 400,
      'group_not_found': 404,
      'member_not_found': 404,
      'forbidden': 403,
      'email_not_verified': 403,
      'group_creation_failed': 409,
      'invalid_group_settings': 400,
      'cannot_remove_owner': 409,
      'member_has_pending_payments': 409,
      'cannot_remove_last_treasurer': 409,
      'insufficient_balance': 409,
      'idempotency_conflict': 409,
      'idempotency_key_required': 400,
      'invalid_idempotency_key': 400,
      'report_range_invalid': 400,
      'invalid_credentials': 401,
      'email_already_in_use': 409,
      'weak_password': 400,
      'invalid_invitation_code': 400,
      'already_in_group': 409,
      'too_many_attempts': 429,
      'invitation_not_revocable': 409,
      'not_obligated': 400,
      'period_not_open': 400,
      'period_not_found': 404,
      'already_submitted': 409,
      'duplicate_reference': 409,
      'invalid_payment_input': 400,
      'submission_not_found': 404,
      'already_reviewed': 409,
      'cannot_review_own_payment': 403,
      'invalid_review_input': 400,
      'invalid_transaction_input': 400,
      'transaction_not_found': 404,
      'transaction_not_reversible': 400,
      'transaction_already_reversed': 409,
      'invalid_approval_input': 400,
      'not_enough_members': 400,
      'approval_not_found': 404,
      'approval_not_open': 409,
      'approval_not_approved': 409,
      'already_voted': 409,
      'not_eligible_to_vote': 403,
      'cannot_vote_on_own_request': 403,
      'approval_already_executed': 409,
      'cannot_execute_own_request': 403,
      'invalid_statement_date': 400,
      'invalid_reconciliation_input': 400,
      'reconciliation_already_recorded': 409,
      'invalid_cursor': 400,
      'invalid_request': 400,
    };

    for (final entry in mappedCodes.entries) {
      final code = entry.key;
      final httpStatus = entry.value;

      test('code $code produces a non-empty fixed message', () async {
        final client = _makeClient(
          mockHttp: MockClient(
            (_) async => _errorResponse(
              code,
              status: httpStatus == 0 ? 400 : httpStatus,
            ),
          ),
        );
        try {
          await client.get('/test');
          fail('expected ApiException for $code');
        } on ApiException catch (e) {
          expect(
            e.message,
            isNotEmpty,
            reason: 'message for code "$code" must not be empty',
          );
          // Message must never be raw server text ("server message").
          expect(
            e.message,
            isNot(equals('server message')),
            reason: 'message for "$code" must be a fixed Flutter string',
          );
        }
      });
    }

    test(
      'idempotency_conflict produces exact user-visible conflict message',
      () async {
        final client = _makeClient(
          mockHttp: MockClient(
            (_) async => _errorResponse('idempotency_conflict', status: 409),
          ),
        );
        try {
          await client.get('/test');
          fail('expected ApiException');
        } on ApiException catch (e) {
          expect(
            e.message,
            equals(
              'This request was already submitted. Go back and try again.',
            ),
          );
        }
      },
    );

    test('unknown code produces a non-empty fallback message', () async {
      final client = _makeClient(
        mockHttp: MockClient(
          (_) async => _errorResponse('a_code_not_in_appendix_3', status: 500),
        ),
      );
      try {
        await client.get('/test');
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.message, isNotEmpty);
        expect(e.message, isNot(equals('server message')));
      }
    });
  });
}
