/// API-backed implementation of [PaymentsRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/payment_submission.dart';
import '../../domain/entities/pending_review.dart';
import '../../domain/entities/rejection_reason.dart';
import '../../domain/payment_review_exception.dart';
import '../../domain/payment_submission_exception.dart';
import '../../domain/repositories/payments_repository.dart';

/// Implementation of [PaymentsRepository] communicating with the REST API.
class ApiPaymentsRepository implements PaymentsRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  /// Creates an [ApiPaymentsRepository] using [client].
  const ApiPaymentsRepository({required this.client});

  ApiClient get _client => client;

  @override
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.post(
        '/groups/$groupId/payments',
        body: {
          'periodId': periodId,
          'method': method.name,
          if (reference != null && reference.isNotEmpty) 'reference': reference,
          if (note != null && note.isNotEmpty) 'note': note,
        },
        idempotencyKey: idempotencyKey,
      );
      return _mapSubmission(res);
    } on ApiException catch (e) {
      throw _mapPaymentSubmissionError(e);
    }
  }

  @override
  Future<List<PaymentSubmission>> getMyPayments({
    required String groupId,
  }) async {
    try {
      final res = await _client.getList('/groups/$groupId/payments/my');
      final list = <PaymentSubmission>[];
      for (final item in res) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        list.add(_mapSubmission(item));
      }
      return list;
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) async {
    try {
      final res = await _client.getList('/groups/$groupId/payments/pending');
      final list = <PendingPaymentReview>[];
      for (final item in res) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        list.add(_mapPendingReview(item));
      }
      return list;
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<void> verifyPayment({
    required String groupId,
    required String submissionId,
    String? idempotencyKey,
  }) async {
    try {
      await _client.post(
        '/groups/$groupId/payments/$submissionId/verify',
        idempotencyKey: idempotencyKey,
      );
    } on ApiException catch (e) {
      throw _mapPaymentReviewError(e);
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
    try {
      await _client.post(
        '/groups/$groupId/payments/$submissionId/reject',
        body: {
          'reason': reason.name,
          if (note != null && note.isNotEmpty) 'note': note,
        },
        idempotencyKey: idempotencyKey,
      );
    } on ApiException catch (e) {
      throw _mapPaymentReviewError(e);
    }
  }

  static PaymentSubmission _mapSubmission(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final periodMonthRaw = _requireString(json, 'periodMonth');
    final periodMonth = _parsePeriodMonth(periodMonthRaw);
    final amountPaisa = _requirePaisa(
      json,
      json.containsKey('amountPaisa') ? 'amountPaisa' : 'amount',
    );
    final methodRaw = _requireString(
      json,
      json.containsKey('paymentMethod') ? 'paymentMethod' : 'method',
    );
    final method = _parsePaymentMethod(methodRaw);

    final rawReference = json['reference'];
    if (rawReference != null && rawReference is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawNote = json['note'];
    if (rawNote != null && rawNote is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final statusRaw = _requireString(json, 'status');
    final status = _parsePaymentStatus(statusRaw);

    final submittedAtRaw = _requireString(json, 'submittedAt');
    final submittedAt = parseUtcInstant(submittedAtRaw);

    final rawRejectionReason = json['rejectionReason'];
    if (rawRejectionReason != null && rawRejectionReason is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    final rejectionReason = _parseRejectionReason(
      rawRejectionReason as String?,
    );

    final rawRejectionNote = json['rejectionNote'];
    if (rawRejectionNote != null && rawRejectionNote is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    return PaymentSubmission(
      id: id,
      periodMonth: periodMonth,
      amount: Money.paisa(amountPaisa),
      method: method,
      reference: rawReference as String?,
      note: rawNote as String?,
      submittedAt: submittedAt,
      status: status,
      rejectionReason: rejectionReason,
      rejectionNote: rawRejectionNote as String?,
    );
  }

  static PendingPaymentReview _mapPendingReview(Map<String, dynamic> json) {
    final submissionId = _requireString(json, 'submissionId');
    final memberId = _requireString(json, 'memberId');
    final memberName = _requireString(json, 'memberName');
    final periodMonthRaw = _requireString(json, 'periodMonth');
    final periodMonth = _parsePeriodMonth(periodMonthRaw);
    final amountPaisa = _requirePaisa(json, 'amountPaisa');
    final methodRaw = _requireString(json, 'paymentMethod');
    final method = _parsePaymentMethod(methodRaw);

    final rawReference = json['reference'];
    if (rawReference != null && rawReference is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawNote = json['note'];
    if (rawNote != null && rawNote is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final submittedAtRaw = _requireString(json, 'submittedAt');
    final submittedAt = parseUtcInstant(submittedAtRaw);
    final isOwnSubmission = _requireBool(json, 'isOwnSubmission');

    return PendingPaymentReview(
      submissionId: submissionId,
      memberId: memberId,
      memberName: memberName,
      periodMonth: periodMonth,
      amount: Money.paisa(amountPaisa),
      method: method,
      reference: rawReference as String?,
      note: rawNote as String?,
      submittedAt: submittedAt,
      isOwnSubmission: isOwnSubmission,
    );
  }

  static DateTime _parsePeriodMonth(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return DateTime(parsed.year, parsed.month, 1);
  }

  static PaymentMethod _parsePaymentMethod(String method) {
    return switch (method) {
      'esewa' => PaymentMethod.esewa,
      'khalti' => PaymentMethod.khalti,
      'bankTransfer' => PaymentMethod.bankTransfer,
      'cash' => PaymentMethod.cash,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
  }

  static PaymentStatus _parsePaymentStatus(String status) {
    return switch (status) {
      'pending' || 'pendingVerification' => PaymentStatus.pendingVerification,
      'notSubmitted' => PaymentStatus.notSubmitted,
      'verified' => PaymentStatus.verified,
      'rejected' => PaymentStatus.rejected,
      'overdue' => PaymentStatus.overdue,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
  }

  static RejectionReason? _parseRejectionReason(String? reason) {
    if (reason == null) return null;
    return switch (reason) {
      'notReceived' => RejectionReason.notReceived,
      'wrongAmount' => RejectionReason.wrongAmount,
      'referenceNotFound' => RejectionReason.referenceNotFound,
      'other' => RejectionReason.other,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
  }

  static Exception _mapPaymentSubmissionError(ApiException e) =>
      switch (e.code) {
        'not_obligated' => const PaymentSubmissionException(
          PaymentSubmissionErrorCode.notObligated,
        ),
        'period_not_open' ||
        'period_not_found' => const PaymentSubmissionException(
          PaymentSubmissionErrorCode.periodNotOpen,
        ),
        'already_submitted' => const PaymentSubmissionException(
          PaymentSubmissionErrorCode.alreadySubmitted,
        ),
        'duplicate_reference' => const PaymentSubmissionException(
          PaymentSubmissionErrorCode.duplicateReference,
        ),
        'invalid_payment_input' => const PaymentSubmissionException(
          PaymentSubmissionErrorCode.invalidInput,
        ),
        _ => ApiErrorMapper.map(e),
      };

  static Exception _mapPaymentReviewError(ApiException e) => switch (e.code) {
    'submission_not_found' => const PaymentReviewException(
      PaymentReviewErrorCode.notFound,
    ),
    'already_reviewed' => const PaymentReviewException(
      PaymentReviewErrorCode.alreadyReviewed,
    ),
    'cannot_review_own_payment' => const PaymentReviewException(
      PaymentReviewErrorCode.ownSubmission,
    ),
    'invalid_review_input' => const PaymentReviewException(
      PaymentReviewErrorCode.invalidInput,
    ),
    _ => ApiErrorMapper.map(e),
  };

  static String _requireString(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }

  static bool _requireBool(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v is! bool) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }

  static int _requirePaisa(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v is! int || v < 0) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    return v;
  }
}
