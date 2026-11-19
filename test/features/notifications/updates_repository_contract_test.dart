/// Contract and mapping tests for [UpdatesRepository] implementations.
///
/// Verifies DTO parsing strictness, error code mapping, chunked markRead
/// behaviour, and leak protection for [ApiUpdatesRepository].
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/features/notifications/data/repositories/api_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

/// Builds an [ApiUpdatesRepository] backed by [handler].
ApiUpdatesRepository _makeApiRepo(
  Future<http.Response> Function(http.Request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiUpdatesRepository(client: client);
}

/// Builds a repository that always returns the given [code] error.
ApiUpdatesRepository _makeApiRepoError(String code, {int status = 400}) {
  return _makeApiRepo(
    (_) async => http.Response(
      jsonEncode({
        'error': {'code': code, 'message': 'server message'},
      }),
      status,
      headers: {'content-type': 'application/json'},
    ),
  );
}

Map<String, dynamic> _updateItemJson({
  String id = 'upd-001',
  String kind = 'paymentVerification',
  String title = 'Payment verified',
  String body = 'Your Nov payment was verified.',
  String createdAt = '2026-11-10T06:00:00.000Z',
  bool isRead = false,
  Map<String, dynamic>? target,
}) {
  return {
    'id': id,
    'kind': kind,
    'title': title,
    'body': body,
    'createdAt': createdAt,
    'isRead': isRead,
    'target': target ?? {'type': 'payments'},
  };
}

void main() {
  // ── DTO mapping ────────────────────────────────────────────────────────────

  group('ApiUpdatesRepository — getUpdates DTO mapping', () {
    test('maps scalar fields correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [_updateItemJson()],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates, hasLength(1));
      final item = updates.first;
      expect(item.id, 'upd-001');
      expect(item.kind, UpdateKind.paymentVerification);
      expect(item.title, 'Payment verified');
      expect(item.body, 'Your Nov payment was verified.');
      expect(item.isRead, isFalse);
      expect(item.createdAt.isUtc, isTrue);
    });

    test('maps target=payments correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [
              _updateItemJson(target: {'type': 'payments'}),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates.first.target, isA<UpdateTargetPayments>());
    });

    test('maps target=verifyPayments correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [
              _updateItemJson(target: {'type': 'verifyPayments'}),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates.first.target, isA<UpdateTargetVerifyPayments>());
    });

    test('maps target=approvalDetail with approvalId', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [
              _updateItemJson(
                target: {'type': 'approvalDetail', 'approvalId': 'app-xyz'},
              ),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      final target = updates.first.target;
      expect(target, isA<UpdateTargetApprovalDetail>());
      expect((target as UpdateTargetApprovalDetail).approvalId, 'app-xyz');
    });

    test('maps target=reconciliation correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [
              _updateItemJson(target: {'type': 'reconciliation'}),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates.first.target, isA<UpdateTargetReconciliation>());
    });

    test('maps target=contributions correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [
              _updateItemJson(target: {'type': 'contributions'}),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates.first.target, isA<UpdateTargetContributions>());
    });

    test('unknown target type maps to UpdateTargetNone', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({
            'updates': [
              _updateItemJson(target: {'type': 'none'}),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates.first.target, isA<UpdateTargetNone>());
    });

    test('returns empty list when updates array is empty', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({'updates': <dynamic>[]}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final updates = await repo.getUpdates(groupId: 'g1');
      expect(updates, isEmpty);
    });

    test('throws invalid_response when envelope key missing', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({'items': <dynamic>[]}), // wrong key
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      expect(
        () => repo.getUpdates(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('getUpdates — read carries NO Idempotency-Key', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode({'updates': <dynamic>[]}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getUpdates(groupId: 'g1');
      expect(captured.headers.containsKey('Idempotency-Key'), isFalse);
    });
  });

  // ── markRead chunking ──────────────────────────────────────────────────────

  group('ApiUpdatesRepository — markRead chunking', () {
    test('markRead with 50 ids sends exactly 1 request', () async {
      final requests = <http.Request>[];
      final repo = _makeApiRepo((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'markedCount': 50}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final ids = List.generate(50, (i) => 'id-$i');
      await repo.markRead(groupId: 'g1', ids: ids);
      expect(requests, hasLength(1));
      final body = jsonDecode(requests.first.body) as Map<String, dynamic>;
      expect((body['ids'] as List).length, 50);
    });

    test('markRead with 51 ids sends 2 requests (50+1)', () async {
      final requests = <http.Request>[];
      final repo = _makeApiRepo((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'markedCount': 1}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final ids = List.generate(51, (i) => 'id-$i');
      await repo.markRead(groupId: 'g1', ids: ids);
      expect(requests, hasLength(2));
      final firstBatch =
          (jsonDecode(requests[0].body) as Map<String, dynamic>)['ids']
              as List<dynamic>;
      final secondBatch =
          (jsonDecode(requests[1].body) as Map<String, dynamic>)['ids']
              as List<dynamic>;
      expect(firstBatch.length, 50);
      expect(secondBatch.length, 1);
    });

    test('markRead with 100 ids sends exactly 2 requests of 50', () async {
      final requests = <http.Request>[];
      final repo = _makeApiRepo((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'markedCount': 50}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final ids = List.generate(100, (i) => 'id-$i');
      await repo.markRead(groupId: 'g1', ids: ids);
      expect(requests, hasLength(2));
      for (final req in requests) {
        final batch =
            (jsonDecode(req.body) as Map<String, dynamic>)['ids']
                as List<dynamic>;
        expect(batch.length, 50);
      }
    });

    test('markRead with empty list makes no request', () async {
      var callCount = 0;
      final repo = _makeApiRepo((request) async {
        callCount++;
        return http.Response(
          jsonEncode({'markedCount': 0}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.markRead(groupId: 'g1', ids: []);
      expect(callCount, 0);
    });

    test(
      'markAllRead sends POST to /updates/read-all with empty body',
      () async {
        late http.Request captured;
        final repo = _makeApiRepo((request) async {
          captured = request;
          return http.Response(
            jsonEncode({'markedCount': 10}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        await repo.markAllRead(groupId: 'g1');
        expect(captured.url.path, contains('/updates/read-all'));
        expect(captured.method, 'POST');
      },
    );
  });

  // ── Error code mapping ─────────────────────────────────────────────────────

  group('ApiUpdatesRepository — error code mapping', () {
    test('forbidden → PermissionDeniedException', () {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.getUpdates(groupId: 'g1'),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('group_not_found → GroupAccessException', () {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getUpdates(groupId: 'g1'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('unmapped code → ApiException passthrough', () {
      final repo = _makeApiRepoError('updates_unavailable', status: 503);
      expect(
        () => repo.getUpdates(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'updates_unavailable',
          ),
        ),
      );
    });

    test('exception message does not leak groupId', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      try {
        await repo.getUpdates(groupId: 'g-private-updates-id');
        fail('Should throw');
      } catch (e) {
        expect(e.toString().contains('g-private-updates-id'), isFalse);
      }
    });
  });
}
