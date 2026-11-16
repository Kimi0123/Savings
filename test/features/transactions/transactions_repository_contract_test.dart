/// Contract and mapping tests for [TransactionsRepository] implementations.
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
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/transactions/data/repositories/api_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/domain/transaction_recording_exception.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiTransactionsRepository _makeApiRepo(
  Future<http.Response> Function(http.Request request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiTransactionsRepository(client: client);
}

ApiTransactionsRepository _makeApiRepoError(String code, {int status = 400}) {
  return _makeApiRepo(
    (_) async => http.Response(
      jsonEncode({
        'error': {'code': code, 'message': 'server msg'},
      }),
      status,
      headers: {'content-type': 'application/json'},
    ),
  );
}

Map<String, dynamic> _activityItemJson({
  String id = 'ledger:00000000-0000-0000-0000-000000000001',
  String kind = 'expense',
  String title = 'Permit fees',
  String occurredAt = '2026-11-15T00:00:00.000Z',
  int amountPaisa = 150000,
  String status = 'verified',
  String? memberId = 'u-demo',
  String? memberName = 'Nirvan',
  String? paymentMethod = 'cash',
  String? note = 'Park entry permits',
  String? reversesTransactionId,
  String? reversedByTransactionId,
}) {
  return {
    'id': id,
    'kind': kind,
    'title': title,
    'occurredAt': occurredAt,
    'amountPaisa': amountPaisa,
    'status': status,
    'memberId': ?memberId,
    'memberName': ?memberName,
    'paymentMethod': ?paymentMethod,
    'note': ?note,
    'reversesTransactionId': ?reversesTransactionId,
    'reversedByTransactionId': ?reversedByTransactionId,
  };
}

void main() {
  // ---------------------------------------------------------------------------
  // Mock Implementation Contract
  // ---------------------------------------------------------------------------
  group('TransactionsRepository (Mock)', () {
    test('getTransactions returns seeded records', () async {
      final store = MockGroupStore();
      final repo = MockTransactionsRepository(
        store: store,
        groups: store.groups,
        currentUser: () => const AuthUser(
          id: 'u-demo',
          name: 'Nirvan',
          email: 'nirvan@example.com',
        ),
      );
      final list = await repo.getTransactions(groupId: 'g1');
      expect(list, isNotEmpty);
      expect(list.first.amount.paisa, isPositive);
    });

    test(
      'getTransactions throws GroupAccessException for unknown group',
      () async {
        final store = MockGroupStore();
        final repo = MockTransactionsRepository(
          store: store,
          groups: store.groups,
        );
        await expectLater(
          () => repo.getTransactions(groupId: 'unknown-group'),
          throwsA(isA<GroupAccessException>()),
        );
      },
    );
  });

  // ---------------------------------------------------------------------------
  // getTransactions (API Pagination)
  // ---------------------------------------------------------------------------
  group('TransactionsRepository — getTransactions (API Pagination)', () {
    test('fetches multiple pages until hasMore is false', () async {
      final requestedCursors = <String?>[];
      final repo = _makeApiRepo((req) async {
        final cursor = req.url.queryParameters['cursor'];
        requestedCursors.add(cursor);

        if (cursor == null) {
          return http.Response(
            jsonEncode({
              'items': [_activityItemJson(id: 'item-1')],
              'nextCursor': 'cur-1',
              'hasMore': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (cursor == 'cur-1') {
          return http.Response(
            jsonEncode({
              'items': [_activityItemJson(id: 'item-2')],
              'nextCursor': 'cur-2',
              'hasMore': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else {
          return http.Response(
            jsonEncode({
              'items': [_activityItemJson(id: 'item-3')],
              'nextCursor': null,
              'hasMore': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
      });

      final transactions = await repo.getTransactions(groupId: 'g1');
      expect(transactions.length, 3);
      expect(transactions.map((t) => t.id).toList(), [
        'item-1',
        'item-2',
        'item-3',
      ]);
      expect(requestedCursors, [null, 'cur-1', 'cur-2']);
    });

    test('hard cap stops at 20 pages even if hasMore is true', () async {
      var callCount = 0;
      final repo = _makeApiRepo((req) async {
        callCount++;
        return http.Response(
          jsonEncode({
            'items': [_activityItemJson(id: 'item-$callCount')],
            'nextCursor': 'cur-$callCount',
            'hasMore': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final transactions = await repo.getTransactions(groupId: 'g1');
      expect(callCount, 20);
      expect(transactions.length, 20);
    });

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      await expectLater(
        () => repo.getTransactions(groupId: 'unknown'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('malformed item throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({
            'items': ['not-a-map'],
            'nextCursor': null,
            'hasMore': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getTransactions(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // getTransaction (API URL encoding and field mapping)
  // ---------------------------------------------------------------------------
  group('TransactionsRepository — getTransaction (API)', () {
    test('colon-id is URL-encoded in request path', () async {
      late String requestedPath;
      final repo = _makeApiRepo((req) async {
        requestedPath = req.url.path;
        return http.Response(
          jsonEncode(
            _activityItemJson(
              id: 'ledger:12345678-1234-1234-1234-123456789abc',
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final tx = await repo.getTransaction(
        groupId: 'g1',
        transactionId: 'ledger:12345678-1234-1234-1234-123456789abc',
      );
      expect(
        requestedPath,
        contains('/transactions/ledger%3A12345678-1234-1234-1234-123456789abc'),
      );
      expect(tx, isNotNull);
      expect(tx!.id, 'ledger:12345678-1234-1234-1234-123456789abc');
      expect(tx.amount, const Money.paisa(150000));
      expect(tx.status, PaymentStatus.verified);
      expect(tx.paymentMethod, PaymentMethod.cash);
      expect(tx.occurredAt.isUtc, isTrue);
    });

    test('transaction_not_found returns null', () async {
      final repo = _makeApiRepoError('transaction_not_found', status: 404);
      final tx = await repo.getTransaction(
        groupId: 'g1',
        transactionId: 'ledger:missing',
      );
      expect(tx, isNull);
    });

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      await expectLater(
        () => repo.getTransaction(groupId: 'bad-group', transactionId: 't1'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('all ActivityKind values map correctly', () async {
      for (final pair in [
        ('contribution', ActivityKind.contribution),
        ('interest', ActivityKind.interest),
        ('expense', ActivityKind.expense),
        ('withdrawal', ActivityKind.withdrawal),
      ]) {
        final repo = _makeApiRepo(
          (_) async => http.Response(
            jsonEncode(_activityItemJson(kind: pair.$1)),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        final tx = await repo.getTransaction(
          groupId: 'g1',
          transactionId: 't1',
        );
        expect(tx!.kind, equals(pair.$2));
      }
    });

    test('reversal link fields map correctly', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode(
            _activityItemJson(
              reversesTransactionId: 'ledger:original',
              reversedByTransactionId: 'ledger:reversal',
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final tx = await repo.getTransaction(groupId: 'g1', transactionId: 't1');
      expect(tx!.reversesTransactionId, 'ledger:original');
      expect(tx.reversedByTransactionId, 'ledger:reversal');
      expect(tx.isReversal, isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // recordTransaction (API serialization and idempotency)
  // ---------------------------------------------------------------------------
  group('TransactionsRepository — recordTransaction (API)', () {
    test(
      'sends Idempotency-Key header and serializes occurredAt as Nepal start of day',
      () async {
        late http.Request capturedReq;
        final repo = _makeApiRepo((req) async {
          capturedReq = req;
          return http.Response(
            jsonEncode(_activityItemJson(kind: 'interest', amountPaisa: 50000)),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final localDate = DateTime(2026, 11, 15, 14, 30);
        final record = await repo.recordTransaction(
          groupId: 'g1',
          kind: ActivityKind.interest,
          amount: const Money.paisa(50000),
          occurredAt: localDate,
          title: 'Bank Interest',
          note: 'Q3 interest',
          method: PaymentMethod.bankTransfer,
          idempotencyKey: 'tx-key-123',
        );

        expect(capturedReq.headers['Idempotency-Key'], 'tx-key-123');
        final body = jsonDecode(capturedReq.body) as Map<String, dynamic>;
        expect(body['kind'], 'interest');
        expect(body['amountPaisa'], 50000);
        // NPT 2026-11-15 00:00 = UTC 2026-11-14T18:15:00.000Z
        expect(body['occurredAt'], '2026-11-14T18:15:00.000Z');
        expect(body['title'], 'Bank Interest');
        expect(body['note'], 'Q3 interest');
        expect(body['method'], 'bankTransfer');
        expect(record.amount, const Money.paisa(50000));
      },
    );

    test(
      'invalid_transaction_input maps to TransactionRecordingException(invalidInput)',
      () async {
        final repo = _makeApiRepoError(
          'invalid_transaction_input',
          status: 400,
        );
        await expectLater(
          () => repo.recordTransaction(
            groupId: 'g1',
            kind: ActivityKind.expense,
            amount: const Money.paisa(100),
            occurredAt: DateTime(2026, 11, 15),
            title: 'Test',
          ),
          throwsA(
            isA<TransactionRecordingException>().having(
              (e) => e.code,
              'code',
              TransactionRecordingErrorCode.invalidInput,
            ),
          ),
        );
      },
    );

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      await expectLater(
        () => repo.recordTransaction(
          groupId: 'bad-g',
          kind: ActivityKind.expense,
          amount: const Money.paisa(100),
          occurredAt: DateTime(2026, 11, 15),
          title: 'Test',
        ),
        throwsA(isA<GroupAccessException>()),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // reverseTransaction (API error mapping and idempotency)
  // ---------------------------------------------------------------------------
  group('TransactionsRepository — reverseTransaction (API)', () {
    test('sends Idempotency-Key and encodes transactionId in path', () async {
      late http.Request capturedReq;
      final repo = _makeApiRepo((req) async {
        capturedReq = req;
        return http.Response(
          jsonEncode(
            _activityItemJson(
              id: 'ledger:rev-1',
              reversesTransactionId: 'ledger:orig-1',
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final result = await repo.reverseTransaction(
        groupId: 'g1',
        transactionId: 'ledger:orig-1',
        reason: 'Duplicate entry',
        idempotencyKey: 'rev-key-456',
      );

      expect(capturedReq.headers['Idempotency-Key'], 'rev-key-456');
      expect(
        capturedReq.url.path,
        contains('/transactions/ledger%3Aorig-1/reverse'),
      );
      final body = jsonDecode(capturedReq.body) as Map<String, dynamic>;
      expect(body['reason'], 'Duplicate entry');
      expect(result.id, 'ledger:rev-1');
      expect(result.reversesTransactionId, 'ledger:orig-1');
    });

    test(
      'transaction_not_found maps to TransactionRecordingException(notFound)',
      () async {
        final repo = _makeApiRepoError('transaction_not_found', status: 404);
        await expectLater(
          () => repo.reverseTransaction(
            groupId: 'g1',
            transactionId: 'ledger:missing',
            reason: 'Correction',
          ),
          throwsA(
            isA<TransactionRecordingException>().having(
              (e) => e.code,
              'code',
              TransactionRecordingErrorCode.notFound,
            ),
          ),
        );
      },
    );

    test(
      'transaction_not_reversible maps to TransactionRecordingException(notReversible)',
      () async {
        final repo = _makeApiRepoError(
          'transaction_not_reversible',
          status: 400,
        );
        await expectLater(
          () => repo.reverseTransaction(
            groupId: 'g1',
            transactionId: 'ledger:t1',
            reason: 'Correction',
          ),
          throwsA(
            isA<TransactionRecordingException>().having(
              (e) => e.code,
              'code',
              TransactionRecordingErrorCode.notReversible,
            ),
          ),
        );
      },
    );

    test(
      'transaction_already_reversed maps to TransactionRecordingException(alreadyReversed)',
      () async {
        final repo = _makeApiRepoError(
          'transaction_already_reversed',
          status: 409,
        );
        await expectLater(
          () => repo.reverseTransaction(
            groupId: 'g1',
            transactionId: 'ledger:t1',
            reason: 'Correction',
          ),
          throwsA(
            isA<TransactionRecordingException>().having(
              (e) => e.code,
              'code',
              TransactionRecordingErrorCode.alreadyReversed,
            ),
          ),
        );
      },
    );
  });
}
