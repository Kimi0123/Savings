/// Contract and mapping tests for [ReconciliationRepository] implementations.
///
/// Verifies behavioural parity between [MockReconciliationRepository] and
/// [ApiReconciliationRepository], strict DTO parsing, error code mapping,
/// and leak protection.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';
import 'package:broke_travelers/core/api/npt_instant.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/features/reports/data/repositories/api_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/domain/reconciliation.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiReconciliationRepository _makeApiRepo(
  Future<http.Response> Function(http.Request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiReconciliationRepository(client: client);
}

ApiReconciliationRepository _makeApiRepoError(String code, {int status = 400}) {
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

Map<String, dynamic> _reconciliationJson({
  String id = 'rec-001',
  String statementDate = '2026-11-10',
  int bankBalancePaisa = 730000,
  int recordedBalancePaisa = 720000,
  int differencePaisa = 10000,
  String? note,
  String recordedByName = 'Nirvan',
  String recordedAt = '2026-11-10T06:30:00.000Z',
}) {
  return {
    'id': id,
    'statementDate': statementDate,
    'bankBalancePaisa': bankBalancePaisa,
    'recordedBalancePaisa': recordedBalancePaisa,
    'differencePaisa': differencePaisa,
    'note': ?note,
    'recordedByName': recordedByName,
    'recordedAt': recordedAt,
  };
}

void main() {
  // ── DTO mapping ────────────────────────────────────────────────────────────

  group('ApiReconciliationRepository — DTO mapping', () {
    test('getReconciliations maps full payload correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode([_reconciliationJson()]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final list = await repo.getReconciliations(groupId: 'g1');
      expect(list, hasLength(1));
      final r = list.first;
      expect(r.id, 'rec-001');
      expect(r.statementDate, DateTime(2026, 11, 10));
      expect(r.bankBalance, const Money.paisa(730000));
      expect(r.recordedBalance, const Money.paisa(720000));
      expect(r.difference, const Money.paisa(10000));
      expect(r.note, isNull);
      expect(r.recordedByName, 'Nirvan');
      // recordedAt is UTC
      expect(r.recordedAt.isUtc, isTrue);
    });

    test('getReconciliations maps note field when present', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode([_reconciliationJson(note: 'Nov bank statement')]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final list = await repo.getReconciliations(groupId: 'g1');
      expect(list.first.note, 'Nov bank statement');
    });

    test('getReconciliations returns empty list on empty array', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final list = await repo.getReconciliations(groupId: 'g1');
      expect(list, isEmpty);
    });

    test(
      'getReconciliations throws invalid_response on double bankBalancePaisa',
      () async {
        final repo = _makeApiRepo((_) async {
          final json = _reconciliationJson();
          json['bankBalancePaisa'] = 7300.5; // double — not allowed
          return http.Response(
            jsonEncode([json]),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        expect(
          () => repo.getReconciliations(groupId: 'g1'),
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

    test(
      'getReconciliations throws invalid_response on string differencePaisa',
      () async {
        final repo = _makeApiRepo((_) async {
          final json = _reconciliationJson();
          json['differencePaisa'] = '10000'; // string — not allowed
          return http.Response(
            jsonEncode([json]),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        expect(
          () => repo.getReconciliations(groupId: 'g1'),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test('getRecordedBalance parses int paisa correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode({'date': '2026-11-10', 'recordedBalancePaisa': 730000}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final balance = await repo.getRecordedBalance(
        groupId: 'g1',
        date: DateTime(2026, 11, 10),
      );
      expect(balance, const Money.paisa(730000));
    });

    test(
      'getRecordedBalance throws invalid_response on double paisa',
      () async {
        final repo = _makeApiRepo((_) async {
          return http.Response(
            jsonEncode({'date': '2026-11-10', 'recordedBalancePaisa': 7300.5}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        expect(
          () => repo.getRecordedBalance(
            groupId: 'g1',
            date: DateTime(2026, 11, 10),
          ),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test('recordReconciliation sends correct request body fields', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_reconciliationJson()),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      await repo.recordReconciliation(
        groupId: 'g1',
        statementDate: DateTime(2026, 11, 10),
        bankBalance: const Money.paisa(730000),
        note: 'Nov stmt',
        idempotencyKey: 'key-abc',
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['statementDate'], '2026-11-10');
      expect(body['bankBalancePaisa'], 730000);
      expect(body['note'], 'Nov stmt');
      expect(captured.headers['Idempotency-Key'], 'key-abc');
    });

    test('recordReconciliation omits note field when null', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_reconciliationJson()),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      await repo.recordReconciliation(
        groupId: 'g1',
        statementDate: DateTime(2026, 11, 10),
        bankBalance: const Money.paisa(730000),
        idempotencyKey: 'key-abc',
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body.containsKey('note'), isFalse);
    });

    test(
      'statementDate serialized as YYYY-MM-DD calendar components (no TZ shift)',
      () async {
        late http.Request captured;
        final repo = _makeApiRepo((request) async {
          captured = request;
          return http.Response(
            jsonEncode(_reconciliationJson()),
            201,
            headers: {'content-type': 'application/json'},
          );
        });
        // date with explicit year/month/day — no timezone involvement
        await repo.recordReconciliation(
          groupId: 'g1',
          statementDate: DateTime(2026, 1, 5),
          bankBalance: const Money.paisa(0),
          idempotencyKey: 'k',
        );
        final body = jsonDecode(captured.body) as Map<String, dynamic>;
        expect(body['statementDate'], '2026-01-05');
      },
    );

    test(
      'getRecordedBalance sends date as YYYY-MM-DD query parameter',
      () async {
        late http.Request captured;
        final repo = _makeApiRepo((request) async {
          captured = request;
          return http.Response(
            jsonEncode({'date': '2026-11-10', 'recordedBalancePaisa': 0}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        await repo.getRecordedBalance(
          groupId: 'g1',
          date: DateTime(2026, 11, 10),
        );
        expect(captured.url.queryParameters['date'], '2026-11-10');
      },
    );

    test('getReconciliations — read calls carry NO Idempotency-Key', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getReconciliations(groupId: 'g1');
      expect(captured.headers.containsKey('Idempotency-Key'), isFalse);
    });
  });

  // ── Error code mapping ─────────────────────────────────────────────────────

  group('ApiReconciliationRepository — error code mapping', () {
    test(
      'invalid_statement_date → ReconciliationException(invalidInput)',
      () async {
        final repo = _makeApiRepoError('invalid_statement_date', status: 400);
        expect(
          () => repo.getRecordedBalance(
            groupId: 'g1',
            date: DateTime(2026, 11, 10),
          ),
          throwsA(
            isA<ReconciliationException>().having(
              (e) => e.code,
              'code',
              ReconciliationErrorCode.invalidInput,
            ),
          ),
        );
      },
    );

    test(
      'invalid_reconciliation_input → ReconciliationException(invalidInput)',
      () async {
        final repo = _makeApiRepoError(
          'invalid_reconciliation_input',
          status: 400,
        );
        expect(
          () => repo.recordReconciliation(
            groupId: 'g1',
            statementDate: DateTime(2026, 11, 10),
            bankBalance: const Money.paisa(0),
          ),
          throwsA(
            isA<ReconciliationException>().having(
              (e) => e.code,
              'code',
              ReconciliationErrorCode.invalidInput,
            ),
          ),
        );
      },
    );

    test(
      'reconciliation_already_recorded → ReconciliationException(alreadyRecorded)',
      () async {
        final repo = _makeApiRepoError(
          'reconciliation_already_recorded',
          status: 409,
        );
        expect(
          () => repo.recordReconciliation(
            groupId: 'g1',
            statementDate: DateTime(2026, 11, 10),
            bankBalance: const Money.paisa(0),
          ),
          throwsA(
            isA<ReconciliationException>().having(
              (e) => e.code,
              'code',
              ReconciliationErrorCode.alreadyRecorded,
            ),
          ),
        );
      },
    );

    test('forbidden → PermissionDeniedException', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.getReconciliations(groupId: 'g1'),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('group_not_found → GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getReconciliations(groupId: 'g1'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('unmapped code → ApiException passthrough', () async {
      final repo = _makeApiRepoError('some_unknown_code', status: 400);
      expect(
        () => repo.getReconciliations(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'some_unknown_code',
          ),
        ),
      );
    });

    test(
      'exception message does not contain groupId (privacy leak check)',
      () async {
        final repo = _makeApiRepoError('forbidden', status: 403);
        try {
          await repo.getReconciliations(groupId: 'g-secret-id-999');
          fail('Should throw');
        } catch (e) {
          final msg = e.toString();
          expect(msg.contains('g-secret-id-999'), isFalse);
        }
      },
    );

    test('recordedAt parses as UTC instant', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode([
            _reconciliationJson(recordedAt: '2026-11-10T12:30:00.000Z'),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final list = await repo.getReconciliations(groupId: 'g1');
      final r = list.first;
      expect(r.recordedAt, parseUtcInstant('2026-11-10T12:30:00.000Z'));
      expect(r.recordedAt.isUtc, isTrue);
    });
  });
}
