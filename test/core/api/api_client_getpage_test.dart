import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';

class _FakeTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async =>
      'test-token';
}

ApiClient _makeClient({required MockClient mockHttp}) {
  return ApiClient(
    config: ApiConfig.forTest('https://api.example.com/v1'),
    tokenProvider: _FakeTokenProvider(),
    client: mockHttp,
    firstRequestTimeout: const Duration(seconds: 5),
    subsequentRequestTimeout: const Duration(seconds: 5),
  );
}

void main() {
  group('ApiClient.getPage', () {
    test('parses valid paginated response with cursor and hasMore', () async {
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          expect(req.url.path, equals('/v1/groups/g1/transactions'));
          expect(req.url.queryParameters['limit'], equals('50'));
          return http.Response(
            jsonEncode({
              'items': [
                {'id': 'ledger:1'},
                {'id': 'ledger:2'},
              ],
              'nextCursor': 'cursor-abc',
              'hasMore': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await client.getPage(
        '/groups/g1/transactions',
        queryParameters: {'limit': '50'},
      );

      expect(result.items.length, equals(2));
      expect(result.nextCursor, equals('cursor-abc'));
      expect(result.hasMore, isTrue);
    });

    test('parses terminal page with null cursor and hasMore false', () async {
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'items': <dynamic>[],
              'nextCursor': null,
              'hasMore': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await client.getPage('/groups/g1/transactions');

      expect(result.items, isEmpty);
      expect(result.nextCursor, isNull);
      expect(result.hasMore, isFalse);
    });

    test('rejects top-level JSON array with invalid_response', () async {
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          return http.Response(
            jsonEncode([
              {'id': '1'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(
        () => client.getPage('/groups/g1/transactions'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects non-array items with invalid_response', () async {
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'items': {'id': '1'},
              'nextCursor': null,
              'hasMore': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(
        () => client.getPage('/groups/g1/transactions'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('rejects non-boolean hasMore with invalid_response', () async {
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'items': <dynamic>[],
              'nextCursor': null,
              'hasMore': 'not-a-bool',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(
        () => client.getPage('/groups/g1/transactions'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test(
      'rejects non-string non-null nextCursor with invalid_response',
      () async {
        final client = _makeClient(
          mockHttp: MockClient((req) async {
            return http.Response(
              jsonEncode({
                'items': <dynamic>[],
                'nextCursor': 12345,
                'hasMore': false,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        expect(
          () => client.getPage('/groups/g1/transactions'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'invalid_response',
            ),
          ),
        );
      },
    );

    test('forwards API error envelopes (e.g. group_not_found)', () async {
      final client = _makeClient(
        mockHttp: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'group_not_found',
                'message': 'Group not found',
              },
            }),
            404,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(
        () => client.getPage('/groups/missing/transactions'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'group_not_found'),
        ),
      );
    });
  });
}
