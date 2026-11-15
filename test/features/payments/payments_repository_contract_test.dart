/// Contract and mapping tests for [PaymentsRepository] implementations.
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
import 'package:broke_travelers/features/payments/data/repositories/api_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/payment_review_exception.dart';
import 'package:broke_travelers/features/payments/domain/payment_submission_exception.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiPaymentsRepository _makeApiRepo(
  Future<http.Response> Function(http.Request request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiPaymentsRepository(client: client);
}

ApiPaymentsRepository _makeApiRepoError(String code, {int status = 400}) {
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

Map<String, dynamic> _submissionJson({
  String id = 's1',
  // "YYYY-MM-01" calendar date string, NOT an NPT UTC instant
  String periodMonth = '2026-11-01',
  int amountPaisa = 70000,
  String paymentMethod = 'esewa',
  String? reference = 'ESW-****-1234',
  String? note,
  String status = 'pendingVerification',
  String submittedAt = '2026-11-10T05:00:00.000Z',
  String? rejectionReason,
  String? rejectionNote,
}) {
  return {
    'id': id,
    'periodMonth': periodMonth,
    'amountPaisa': amountPaisa,
    'paymentMethod': paymentMethod,
    'reference': ?reference,
    'note': ?note,
    'status': status,
    'submittedAt': submittedAt,
    'rejectionReason': ?rejectionReason,
    'rejectionNote': ?rejectionNote,
  };
}

Map<String, dynamic> _pendingReviewJson({
  String submissionId = 's1',
  String memberId = 'u-demo',
  String memberName = 'Nirvan',
  String periodMonth = '2026-11-01',
  int amountPaisa = 70000,
  String paymentMethod = 'esewa',
  String? reference = 'ESW-REF-9999',
  String? note,
  String submittedAt = '2026-11-10T05:00:00.000Z',
  bool isOwnSubmission = false,
}) {
  return {
    'submissionId': submissionId,
    'memberId': memberId,
    'memberName': memberName,
    'periodMonth': periodMonth,
    'amountPaisa': amountPaisa,
    'paymentMethod': paymentMethod,
    'reference': ?reference,
    'note': ?note,
    'submittedAt': submittedAt,
    'isOwnSubmission': isOwnSubmission,
  };
}

void main() {
  // ---------------------------------------------------------------------------
  // submitPayment
  // ---------------------------------------------------------------------------
  group('PaymentsRepository — submitPayment (API)', () {
    test(
      'periodMonth "YYYY-MM-01" string parses to DateTime(year, month, 1)',
      () async {
        late http.Request captured;
        final repo = _makeApiRepo((req) async {
          captured = req;
          return http.Response(
            jsonEncode(_submissionJson(periodMonth: '2026-11-01')),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        final sub = await repo.submitPayment(
          groupId: 'g1',
          periodId: 'p1',
          method: PaymentMethod.esewa,
          idempotencyKey: 'key-1',
        );
        expect(sub.periodMonth, equals(DateTime(2026, 11, 1)));
        expect(captured.headers, contains('Idempotency-Key'));
        expect(captured.headers['Idempotency-Key'], 'key-1');
      },
    );

    test('idempotency header is sent', () async {
      late http.Request captured;
      final repo = _makeApiRepo((req) async {
        captured = req;
        return http.Response(
          jsonEncode(_submissionJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.submitPayment(
        groupId: 'g1',
        periodId: 'p1',
        method: PaymentMethod.cash,
        idempotencyKey: 'unique-idem-key',
      );
      expect(captured.headers['Idempotency-Key'], equals('unique-idem-key'));
    });

    test('maps money and method correctly', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode(
            _submissionJson(amountPaisa: 70000, paymentMethod: 'bankTransfer'),
          ),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final sub = await repo.submitPayment(
        groupId: 'g1',
        periodId: 'p1',
        method: PaymentMethod.bankTransfer,
      );
      expect(sub.amount, equals(const Money.paisa(70000)));
      expect(sub.method, equals(PaymentMethod.bankTransfer));
    });

    test('all payment methods map correctly', () async {
      for (final pair in [
        ('esewa', PaymentMethod.esewa),
        ('khalti', PaymentMethod.khalti),
        ('bankTransfer', PaymentMethod.bankTransfer),
        ('cash', PaymentMethod.cash),
      ]) {
        final repo = _makeApiRepo(
          (_) async => http.Response(
            jsonEncode(_submissionJson(paymentMethod: pair.$1)),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        final sub = await repo.submitPayment(
          groupId: 'g1',
          periodId: 'p1',
          method: pair.$2,
        );
        expect(sub.method, equals(pair.$2));
      }
    });

    test('status "pending" maps to pendingVerification', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode(_submissionJson(status: 'pending')),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final sub = await repo.submitPayment(
        groupId: 'g1',
        periodId: 'p1',
        method: PaymentMethod.cash,
      );
      expect(sub.status, equals(PaymentStatus.pendingVerification));
    });

    test('submittedAt is a UTC DateTime', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode(_submissionJson(submittedAt: '2026-11-10T05:00:00.000Z')),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final sub = await repo.submitPayment(
        groupId: 'g1',
        periodId: 'p1',
        method: PaymentMethod.cash,
      );
      expect(sub.submittedAt.isUtc, isTrue);
    });

    test('unknown paymentMethod throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode(_submissionJson(paymentMethod: 'unknown')),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.submitPayment(
          groupId: 'g1',
          periodId: 'p1',
          method: PaymentMethod.cash,
        ),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test(
      'not_obligated maps to PaymentSubmissionException(notObligated)',
      () async {
        final repo = _makeApiRepoError('not_obligated');
        await expectLater(
          () => repo.submitPayment(
            groupId: 'g1',
            periodId: 'p1',
            method: PaymentMethod.cash,
          ),
          throwsA(
            isA<PaymentSubmissionException>().having(
              (e) => e.code,
              'code',
              PaymentSubmissionErrorCode.notObligated,
            ),
          ),
        );
      },
    );

    test(
      'period_not_open maps to PaymentSubmissionException(periodNotOpen)',
      () async {
        final repo = _makeApiRepoError('period_not_open');
        await expectLater(
          () => repo.submitPayment(
            groupId: 'g1',
            periodId: 'p1',
            method: PaymentMethod.cash,
          ),
          throwsA(
            isA<PaymentSubmissionException>().having(
              (e) => e.code,
              'code',
              PaymentSubmissionErrorCode.periodNotOpen,
            ),
          ),
        );
      },
    );

    test(
      'period_not_found maps to PaymentSubmissionException(periodNotOpen)',
      () async {
        final repo = _makeApiRepoError('period_not_found', status: 404);
        await expectLater(
          () => repo.submitPayment(
            groupId: 'g1',
            periodId: 'p1',
            method: PaymentMethod.cash,
          ),
          throwsA(
            isA<PaymentSubmissionException>().having(
              (e) => e.code,
              'code',
              PaymentSubmissionErrorCode.periodNotOpen,
            ),
          ),
        );
      },
    );

    test(
      'already_submitted maps to PaymentSubmissionException(alreadySubmitted)',
      () async {
        final repo = _makeApiRepoError('already_submitted');
        await expectLater(
          () => repo.submitPayment(
            groupId: 'g1',
            periodId: 'p1',
            method: PaymentMethod.cash,
          ),
          throwsA(
            isA<PaymentSubmissionException>().having(
              (e) => e.code,
              'code',
              PaymentSubmissionErrorCode.alreadySubmitted,
            ),
          ),
        );
      },
    );

    test(
      'duplicate_reference maps to PaymentSubmissionException(duplicateReference)',
      () async {
        final repo = _makeApiRepoError('duplicate_reference');
        await expectLater(
          () => repo.submitPayment(
            groupId: 'g1',
            periodId: 'p1',
            method: PaymentMethod.cash,
          ),
          throwsA(
            isA<PaymentSubmissionException>().having(
              (e) => e.code,
              'code',
              PaymentSubmissionErrorCode.duplicateReference,
            ),
          ),
        );
      },
    );

    test(
      'invalid_payment_input maps to PaymentSubmissionException(invalidInput)',
      () async {
        final repo = _makeApiRepoError('invalid_payment_input');
        await expectLater(
          () => repo.submitPayment(
            groupId: 'g1',
            periodId: 'p1',
            method: PaymentMethod.cash,
          ),
          throwsA(
            isA<PaymentSubmissionException>().having(
              (e) => e.code,
              'code',
              PaymentSubmissionErrorCode.invalidInput,
            ),
          ),
        );
      },
    );

    test('group_not_found maps to GroupAccessException', () async {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      await expectLater(
        () => repo.submitPayment(
          groupId: 'g1',
          periodId: 'p1',
          method: PaymentMethod.cash,
        ),
        throwsA(isA<GroupAccessException>()),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // getMyPayments
  // ---------------------------------------------------------------------------
  group('PaymentsRepository — getMyPayments (API)', () {
    test('returns list of PaymentSubmission from bare JSON array', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode([_submissionJson(), _submissionJson(id: 's2')]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final list = await repo.getMyPayments(groupId: 'g1');
      expect(list.length, 2);
    });

    test('JSON object (not array) throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({'submissions': <dynamic>[]}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getMyPayments(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('masked reference is passed through as-is', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode([_submissionJson(reference: 'ESW-****-1234')]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final list = await repo.getMyPayments(groupId: 'g1');
      expect(list.first.reference, equals('ESW-****-1234'));
    });
  });

  // ---------------------------------------------------------------------------
  // getPendingReviews
  // ---------------------------------------------------------------------------
  group('PaymentsRepository — getPendingReviews (API)', () {
    test('returns list of PendingPaymentReview from bare JSON array', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode([
            _pendingReviewJson(),
            _pendingReviewJson(submissionId: 's2'),
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final list = await repo.getPendingReviews(groupId: 'g1');
      expect(list.length, 2);
      expect(list.first.submissionId, 's1');
    });

    test('maps isOwnSubmission correctly', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode([_pendingReviewJson(isOwnSubmission: true)]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final list = await repo.getPendingReviews(groupId: 'g1');
      expect(list.first.isOwnSubmission, isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // verifyPayment
  // ---------------------------------------------------------------------------
  group('PaymentsRepository — verifyPayment (API)', () {
    test('sends Idempotency-Key header', () async {
      late http.Request captured;
      final repo = _makeApiRepo((req) async {
        captured = req;
        return http.Response(
          jsonEncode({
            'submission': _submissionJson(status: 'verified'),
            'ledgerEntry': <String, dynamic>{},
            'ledgerEntryId': 'le-1',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.verifyPayment(
        groupId: 'g1',
        submissionId: 's1',
        idempotencyKey: 'verify-key',
      );
      expect(captured.headers['Idempotency-Key'], equals('verify-key'));
    });

    test(
      'submission_not_found maps to PaymentReviewException(notFound)',
      () async {
        final repo = _makeApiRepoError('submission_not_found', status: 404);
        await expectLater(
          () => repo.verifyPayment(groupId: 'g1', submissionId: 's1'),
          throwsA(
            isA<PaymentReviewException>().having(
              (e) => e.code,
              'code',
              PaymentReviewErrorCode.notFound,
            ),
          ),
        );
      },
    );

    test(
      'already_reviewed maps to PaymentReviewException(alreadyReviewed)',
      () async {
        final repo = _makeApiRepoError('already_reviewed');
        await expectLater(
          () => repo.verifyPayment(groupId: 'g1', submissionId: 's1'),
          throwsA(
            isA<PaymentReviewException>().having(
              (e) => e.code,
              'code',
              PaymentReviewErrorCode.alreadyReviewed,
            ),
          ),
        );
      },
    );

    test(
      'cannot_review_own_payment maps to PaymentReviewException(ownSubmission)',
      () async {
        final repo = _makeApiRepoError('cannot_review_own_payment');
        await expectLater(
          () => repo.verifyPayment(groupId: 'g1', submissionId: 's1'),
          throwsA(
            isA<PaymentReviewException>().having(
              (e) => e.code,
              'code',
              PaymentReviewErrorCode.ownSubmission,
            ),
          ),
        );
      },
    );

    test(
      'invalid_review_input maps to PaymentReviewException(invalidInput)',
      () async {
        final repo = _makeApiRepoError('invalid_review_input');
        await expectLater(
          () => repo.verifyPayment(groupId: 'g1', submissionId: 's1'),
          throwsA(
            isA<PaymentReviewException>().having(
              (e) => e.code,
              'code',
              PaymentReviewErrorCode.invalidInput,
            ),
          ),
        );
      },
    );
  });

  // ---------------------------------------------------------------------------
  // rejectPayment
  // ---------------------------------------------------------------------------
  group('PaymentsRepository — rejectPayment (API)', () {
    test('sends Idempotency-Key header', () async {
      late http.Request captured;
      final repo = _makeApiRepo((req) async {
        captured = req;
        return http.Response(
          jsonEncode({'submission': _submissionJson(status: 'rejected')}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.rejectPayment(
        groupId: 'g1',
        submissionId: 's1',
        reason: RejectionReason.notReceived,
        idempotencyKey: 'reject-key',
      );
      expect(captured.headers['Idempotency-Key'], equals('reject-key'));
    });

    test('all rejection error codes map correctly', () async {
      for (final pair in [
        ('submission_not_found', PaymentReviewErrorCode.notFound, 404),
        ('already_reviewed', PaymentReviewErrorCode.alreadyReviewed, 409),
        (
          'cannot_review_own_payment',
          PaymentReviewErrorCode.ownSubmission,
          403,
        ),
        ('invalid_review_input', PaymentReviewErrorCode.invalidInput, 400),
      ]) {
        final repo = _makeApiRepoError(pair.$1, status: pair.$3);
        await expectLater(
          () => repo.rejectPayment(
            groupId: 'g1',
            submissionId: 's1',
            reason: RejectionReason.notReceived,
          ),
          throwsA(
            isA<PaymentReviewException>().having(
              (e) => e.code,
              'code',
              pair.$2,
            ),
          ),
        );
      }
    });
  });
}
