import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/transactions/domain/entities/transaction_record.dart';
import 'package:broke_travelers/features/transactions/domain/repositories/transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';

class _RecordingTransactionsRepo implements TransactionsRepository {
  final List<String?> recordKeys = [];
  final List<String?> reverseKeys = [];

  bool failRecordWithNetwork = false;
  bool failReverseWithNetwork = false;

  TransactionRecord _makeRecord({required String id, String? reversesId}) {
    return TransactionRecord(
      id: id,
      kind: ActivityKind.expense,
      title: 'Office stationery',
      occurredAt: DateTime(2026, 11, 15),
      amount: const Money.paisa(25000),
      status: PaymentStatus.verified,
      reversesTransactionId: reversesId,
    );
  }

  @override
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    dynamic method,
    String? idempotencyKey,
  }) async {
    recordKeys.add(idempotencyKey);
    if (failRecordWithNetwork) {
      failRecordWithNetwork = false;
      throw const ApiException(code: 'network_error', message: 'Network error');
    }
    return _makeRecord(id: 'ledger:tx-1');
  }

  @override
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  }) async {
    reverseKeys.add(idempotencyKey);
    if (failReverseWithNetwork) {
      failReverseWithNetwork = false;
      throw const ApiException(code: 'network_error', message: 'Network error');
    }
    return _makeRecord(id: 'ledger:tx-rev-1', reversesId: transactionId);
  }

  @override
  Future<List<TransactionRecord>> getTransactions({
    required String groupId,
  }) async => [];

  @override
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  }) async => null;
}

void main() {
  group('Transactions Idempotency Keys', () {
    test(
      'RecordTransactionController generates fresh key, reuses on network retry, discards on success',
      () async {
        final repo = _RecordingTransactionsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            transactionsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          recordTransactionControllerProvider.notifier,
        );

        // 1. First attempt fails with network error
        repo.failRecordWithNetwork = true;
        await expectLater(
          controller.record(
            kind: ActivityKind.expense,
            amount: const Money.paisa(25000),
            occurredAt: DateTime(2026, 11, 15),
            title: 'Office stationery',
          ),
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'network_error'),
          ),
        );

        expect(repo.recordKeys.length, equals(1));
        final firstKey = repo.recordKeys.first;
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));

        // 2. Retry attempt reuses same key
        await controller.record(
          kind: ActivityKind.expense,
          amount: const Money.paisa(25000),
          occurredAt: DateTime(2026, 11, 15),
          title: 'Office stationery',
        );

        expect(repo.recordKeys.length, equals(2));
        expect(repo.recordKeys[1], equals(firstKey));

        // 3. New attempt generates fresh key
        await controller.record(
          kind: ActivityKind.interest,
          amount: const Money.paisa(10000),
          occurredAt: DateTime(2026, 11, 16),
          title: 'Bank interest',
        );

        expect(repo.recordKeys.length, equals(3));
        final freshKey = repo.recordKeys[2];
        expect(freshKey, isNotNull);
        expect(freshKey, isNot(equals(firstKey)));
      },
    );

    test(
      'RecordTransactionController generates new key if input changes after network error',
      () async {
        final repo = _RecordingTransactionsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            transactionsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          recordTransactionControllerProvider.notifier,
        );

        // 1. Initial attempt fails with network error
        repo.failRecordWithNetwork = true;
        await expectLater(
          controller.record(
            kind: ActivityKind.expense,
            amount: const Money.paisa(25000),
            occurredAt: DateTime(2026, 11, 15),
            title: 'Office stationery',
          ),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.recordKeys.first;

        // 2. Retry with changed amount -> must generate new key
        await controller.record(
          kind: ActivityKind.expense,
          amount: const Money.paisa(35000),
          occurredAt: DateTime(2026, 11, 15),
          title: 'Office stationery',
        );
        final key2 = repo.recordKeys.last;
        expect(key2, isNot(equals(key1)));
      },
    );

    test(
      'ReverseTransactionController generates new key if reason changes after network error',
      () async {
        final repo = _RecordingTransactionsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            transactionsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          reverseTransactionControllerProvider.notifier,
        );

        // 1. Initial attempt fails with network error
        repo.failReverseWithNetwork = true;
        await expectLater(
          controller.reverse(
            transactionId: 'ledger:tx-1',
            reason: 'Wrong amount',
          ),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.reverseKeys.first;

        // 2. Retry with changed reason -> must generate new key
        await controller.reverse(
          transactionId: 'ledger:tx-1',
          reason: 'Duplicate entry',
        );
        final key2 = repo.reverseKeys.last;
        expect(key2, isNot(equals(key1)));
      },
    );

    test(
      'ReverseTransactionController generates fresh key, reuses on network retry, discards on success',
      () async {
        final repo = _RecordingTransactionsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            transactionsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          reverseTransactionControllerProvider.notifier,
        );

        // 1. First attempt fails with network error
        repo.failReverseWithNetwork = true;
        await expectLater(
          controller.reverse(
            transactionId: 'ledger:tx-1',
            reason: 'Entered wrong amount',
          ),
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'network_error'),
          ),
        );

        expect(repo.reverseKeys.length, equals(1));
        final firstKey = repo.reverseKeys.first;
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));

        // 2. Retry attempt reuses same key
        await controller.reverse(
          transactionId: 'ledger:tx-1',
          reason: 'Entered wrong amount',
        );

        expect(repo.reverseKeys.length, equals(2));
        expect(repo.reverseKeys[1], equals(firstKey));

        // 3. Reverse on a different transaction generates fresh key
        await controller.reverse(
          transactionId: 'ledger:tx-2',
          reason: 'Duplicate entry',
        );

        expect(repo.reverseKeys.length, equals(3));
        final freshKey = repo.reverseKeys[2];
        expect(freshKey, isNotNull);
        expect(freshKey, isNot(equals(firstKey)));
      },
    );
  });
}
