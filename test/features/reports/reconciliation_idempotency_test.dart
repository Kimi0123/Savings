import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/reports/domain/reconciliation.dart';
import 'package:broke_travelers/features/reports/domain/repositories/reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';

class _RecordingReconciliationRepo implements ReconciliationRepository {
  final List<String?> recordedKeys = [];
  Object? failWith;

  Reconciliation _sampleReconciliation({
    String id = 'rec-1',
    DateTime? date,
    Money? bankBalance,
  }) {
    return Reconciliation(
      id: id,
      statementDate: date ?? DateTime(2026, 11, 10),
      bankBalance: bankBalance ?? const Money.paisa(500000),
      recordedBalance: const Money.paisa(500000),
      difference: const Money.paisa(0),
      note: null,
      recordedByName: 'Nirvan',
      recordedAt: DateTime(2026, 11, 10, 12, 0),
    );
  }

  @override
  Future<List<Reconciliation>> getReconciliations({
    required String groupId,
  }) async => [];

  @override
  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  }) async => const Money.paisa(500000);

  @override
  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  }) async {
    recordedKeys.add(idempotencyKey);
    if (failWith != null) {
      final err = failWith!;
      failWith = null;
      throw err;
    }
    return _sampleReconciliation(date: statementDate, bankBalance: bankBalance);
  }
}

ProviderContainer _makeContainer(_RecordingReconciliationRepo repo) {
  final container = ProviderContainer(
    overrides: [
      ...testAuthOverrides(
        fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
      ),
      reconciliationRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('RecordReconciliationController idempotency key retention matrix', () {
    test('network_error keeps the key on retry', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'network_error',
        message: 'No connection',
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[0], isNotNull);
      expect(repo.recordedKeys[1], equals(repo.recordedKeys[0]));
    });

    test('HTTP 502 keeps the key on retry', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'bad_gateway',
        message: 'Bad gateway',
        httpStatus: 502,
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(repo.recordedKeys[0]));
    });

    test('HTTP 504 keeps the key on retry', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'gateway_timeout',
        message: 'Timeout',
        httpStatus: 504,
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(repo.recordedKeys[0]));
    });

    test('invalid_response keeps the key on retry', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'invalid_response',
        message: 'Malformed',
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(repo.recordedKeys[0]));
    });

    test('unknown_error keeps the key on retry', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'unknown_error',
        message: 'Unknown',
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(repo.recordedKeys[0]));
    });

    test('HTTP 400 clears key -> new key generated on next attempt', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'invalid_reconciliation_input',
        message: 'Bad input',
        httpStatus: 400,
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(repo.recordedKeys[0])));
    });

    test('HTTP 409 clears key -> new key generated on next attempt', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'reconciliation_already_recorded',
        message: 'Already recorded',
        httpStatus: 409,
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(repo.recordedKeys[0])));
    });

    test(
      'idempotency_conflict clears key -> new key generated on next attempt',
      () async {
        final repo = _RecordingReconciliationRepo();
        final container = _makeContainer(repo);

        repo.failWith = const ApiException(
          code: 'idempotency_conflict',
          message: 'Conflict',
          httpStatus: 409,
        );

        final date = DateTime(2026, 11, 10);
        const balance = Money.paisa(500000);

        try {
          await container
              .read(recordReconciliationControllerProvider.notifier)
              .record(statementDate: date, bankBalance: balance);
          fail('Should fail');
        } catch (_) {}

        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);

        expect(repo.recordedKeys.length, 2);
        expect(repo.recordedKeys[1], isNot(equals(repo.recordedKeys[0])));
      },
    );

    test('success clears key -> next record gets a fresh key', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: balance);

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(repo.recordedKeys[0])));
    });

    test('input change clears key even after network_error', () async {
      final repo = _RecordingReconciliationRepo();
      final container = _makeContainer(repo);

      repo.failWith = const ApiException(
        code: 'network_error',
        message: 'No connection',
      );

      final date = DateTime(2026, 11, 10);
      const balance = Money.paisa(500000);

      try {
        await container
            .read(recordReconciliationControllerProvider.notifier)
            .record(statementDate: date, bankBalance: balance);
        fail('Should fail');
      } catch (_) {}

      // Input changes from 5000 to 6000
      await container
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: date, bankBalance: const Money.paisa(600000));

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(repo.recordedKeys[0])));
    });
  });
}
