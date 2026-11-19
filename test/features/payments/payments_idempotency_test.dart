import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/payments/domain/entities/payment_submission.dart';
import 'package:broke_travelers/features/payments/domain/entities/pending_review.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/features/payments/domain/repositories/payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';

class _RecordingPaymentsRepo implements PaymentsRepository {
  final List<String?> submitKeys = [];
  final List<String?> verifyKeys = [];
  final List<String?> rejectKeys = [];

  bool failSubmitWithNetwork = false;
  bool failVerifyWithNetwork = false;
  bool failRejectWithNetwork = false;

  @override
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  }) async {
    submitKeys.add(idempotencyKey);
    if (failSubmitWithNetwork) {
      failSubmitWithNetwork = false;
      throw const ApiException(code: 'network_error', message: 'Network error');
    }
    return PaymentSubmission(
      id: 'sub-1',
      periodMonth: DateTime(2026, 11, 1),
      amount: const Money.paisa(50000),
      method: method,
      reference: reference,
      note: note,
      status: PaymentStatus.pendingVerification,
      submittedAt: DateTime(2026, 11, 2),
    );
  }

  @override
  Future<void> verifyPayment({
    required String groupId,
    required String submissionId,
    String? idempotencyKey,
  }) async {
    verifyKeys.add(idempotencyKey);
    if (failVerifyWithNetwork) {
      failVerifyWithNetwork = false;
      throw const ApiException(code: 'network_error', message: 'Network error');
    }
  }

  @override
  Future<void> rejectPayment({
    required String groupId,
    required String submissionId,
    required RejectionReason reason,
    String? note,
    String? idempotencyKey,
  }) async {
    rejectKeys.add(idempotencyKey);
    if (failRejectWithNetwork) {
      failRejectWithNetwork = false;
      throw const ApiException(code: 'network_error', message: 'Network error');
    }
  }

  @override
  Future<List<PaymentSubmission>> getMyPayments({
    required String groupId,
  }) async => [];

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) async => [];
}

void main() {
  group('Payments Idempotency Keys', () {
    test(
      'SubmitPaymentController generates fresh key, reuses on network retry, discards on success',
      () async {
        final repo = _RecordingPaymentsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            paymentsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          submitPaymentControllerProvider.notifier,
        );

        // 1. First attempt fails with network error
        repo.failSubmitWithNetwork = true;
        await expectLater(
          controller.submit(periodId: '2026-11', method: PaymentMethod.esewa),
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'network_error'),
          ),
        );

        expect(repo.submitKeys.length, equals(1));
        final firstKey = repo.submitKeys.first;
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));

        // 2. Retry attempt reuses the same key
        await controller.submit(
          periodId: '2026-11',
          method: PaymentMethod.esewa,
        );

        expect(repo.submitKeys.length, equals(2));
        expect(repo.submitKeys[1], equals(firstKey));

        // 3. New separate attempt generates a fresh, distinct key
        await controller.submit(
          periodId: '2026-12',
          method: PaymentMethod.khalti,
        );

        expect(repo.submitKeys.length, equals(3));
        final freshKey = repo.submitKeys[2];
        expect(freshKey, isNotNull);
        expect(freshKey, isNot(equals(firstKey)));
      },
    );

    test(
      'ReviewPaymentController verify generates fresh key, reuses on network retry, discards on success',
      () async {
        final repo = _RecordingPaymentsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            paymentsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          reviewPaymentControllerProvider.notifier,
        );

        // 1. First attempt fails with network error
        repo.failVerifyWithNetwork = true;
        await expectLater(
          controller.verify('sub-1'),
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'network_error'),
          ),
        );

        expect(repo.verifyKeys.length, equals(1));
        final firstKey = repo.verifyKeys.first;
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));

        // 2. Retry attempt reuses same key
        await controller.verify('sub-1');

        expect(repo.verifyKeys.length, equals(2));
        expect(repo.verifyKeys[1], equals(firstKey));

        // 3. Subsequent verify on another submission generates a fresh key
        await controller.verify('sub-2');

        expect(repo.verifyKeys.length, equals(3));
        final freshKey = repo.verifyKeys[2];
        expect(freshKey, isNotNull);
        expect(freshKey, isNot(equals(firstKey)));
      },
    );

    test(
      'ReviewPaymentController reject generates fresh key, reuses on network retry, discards on success',
      () async {
        final repo = _RecordingPaymentsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            paymentsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          reviewPaymentControllerProvider.notifier,
        );

        // 1. First attempt fails with network error
        repo.failRejectWithNetwork = true;
        await expectLater(
          controller.reject(
            'sub-1',
            RejectionReason.notReceived,
            'Not received',
          ),
          throwsA(
            isA<ApiException>().having((e) => e.code, 'code', 'network_error'),
          ),
        );

        expect(repo.rejectKeys.length, equals(1));
        final firstKey = repo.rejectKeys.first;
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));

        // 2. Retry attempt reuses same key
        await controller.reject(
          'sub-1',
          RejectionReason.notReceived,
          'Not received',
        );

        expect(repo.rejectKeys.length, equals(2));
        expect(repo.rejectKeys[1], equals(firstKey));

        // 3. Subsequent reject generates a fresh key
        await controller.reject('sub-2', RejectionReason.wrongAmount, null);

        expect(repo.rejectKeys.length, equals(3));
        final freshKey = repo.rejectKeys[2];
        expect(freshKey, isNotNull);
        expect(freshKey, isNot(equals(firstKey)));
      },
    );

    test(
      'SubmitPaymentController generates new key if input changes after network error',
      () async {
        final repo = _RecordingPaymentsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            paymentsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          submitPaymentControllerProvider.notifier,
        );

        // 1. Initial attempt fails with network error
        repo.failSubmitWithNetwork = true;
        await expectLater(
          controller.submit(
            periodId: '2026-11',
            method: PaymentMethod.esewa,
            reference: 'REF-1111',
          ),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.submitKeys.first;

        // 2. Retry with changed reference -> new key
        await controller.submit(
          periodId: '2026-11',
          method: PaymentMethod.esewa,
          reference: 'REF-2222',
        );
        final key2 = repo.submitKeys.last;
        expect(key2, isNot(equals(key1)));
      },
    );

    test(
      'ReviewPaymentController reject generates new key if reason changes after network error',
      () async {
        final repo = _RecordingPaymentsRepo();
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            paymentsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          reviewPaymentControllerProvider.notifier,
        );

        // 1. Initial attempt fails with network error
        repo.failRejectWithNetwork = true;
        await expectLater(
          controller.reject(
            'sub-1',
            RejectionReason.notReceived,
            'Not received',
          ),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.rejectKeys.first;

        // 2. Retry with changed reason -> new key
        await controller.reject(
          'sub-1',
          RejectionReason.wrongAmount,
          'Not received',
        );
        final key2 = repo.rejectKeys.last;
        expect(key2, isNot(equals(key1)));
      },
    );
  });
}
