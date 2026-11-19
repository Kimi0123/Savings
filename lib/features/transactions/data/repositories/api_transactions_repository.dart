/// API-backed implementation of [TransactionsRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/repositories/transactions_repository.dart';
import '../../domain/transaction_recording_exception.dart';

/// Implementation of [TransactionsRepository] communicating with the REST API.
class ApiTransactionsRepository implements TransactionsRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  /// Creates an [ApiTransactionsRepository] using [client].
  const ApiTransactionsRepository({required this.client});

  ApiClient get _client => client;

  /// Maximum number of pages to fetch when paginating transactions.
  static const _maxPages = 20;

  /// Number of items to request per page.
  static const _pageLimit = 50;

  @override
  Future<List<TransactionRecord>> getTransactions({
    required String groupId,
  }) async {
    try {
      final results = <TransactionRecord>[];
      String? cursor;
      var pageCount = 0;

      do {
        final queryParameters = <String, String>{'limit': '$_pageLimit'};
        if (cursor != null) queryParameters['cursor'] = cursor;

        final page = await _client.getPage(
          '/groups/$groupId/transactions',
          queryParameters: queryParameters,
        );

        for (final item in page.items) {
          if (item is! Map<String, dynamic>) {
            throw const ApiException(
              code: 'invalid_response',
              message: 'Received an unexpected response from the server.',
            );
          }
          results.add(_mapActivityItem(item));
        }

        cursor = page.hasMore ? page.nextCursor : null;
        pageCount++;
      } while (cursor != null && pageCount < _maxPages);

      return results;
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  }) async {
    try {
      final encodedId = Uri.encodeComponent(transactionId);
      final res = await _client.get('/groups/$groupId/transactions/$encodedId');
      return _mapActivityItem(res);
    } on ApiException catch (e) {
      if (e.code == 'transaction_not_found') return null;
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.post(
        '/groups/$groupId/transactions',
        body: {
          'kind': kind.name,
          'amountPaisa': amount.paisa,
          'occurredAt': serializeOccurredAt(occurredAt),
          'title': title,
          if (note != null && note.isNotEmpty) 'note': note,
          if (method != null) 'method': method.name,
        },
        idempotencyKey: idempotencyKey,
      );
      return _mapActivityItem(res);
    } on ApiException catch (e) {
      throw _mapTransactionError(e);
    }
  }

  @override
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  }) async {
    try {
      final encodedId = Uri.encodeComponent(transactionId);
      final res = await _client.post(
        '/groups/$groupId/transactions/$encodedId/reverse',
        body: {'reason': reason},
        idempotencyKey: idempotencyKey,
      );
      return _mapActivityItem(res);
    } on ApiException catch (e) {
      throw _mapTransactionError(e);
    }
  }

  static TransactionRecord _mapActivityItem(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final kindRaw = _requireString(json, 'kind');
    final kind = _parseActivityKind(kindRaw);
    final title = _requireString(json, 'title');
    final occurredAtRaw = _requireString(json, 'occurredAt');
    final occurredAt = parseUtcInstant(occurredAtRaw);
    final amountPaisa = _requirePaisa(json, 'amountPaisa');
    final statusRaw = _requireString(json, 'status');
    final status = _parsePaymentStatus(statusRaw);

    final rawMemberId = json['memberId'];
    if (rawMemberId != null && rawMemberId is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawMemberName = json['memberName'];
    if (rawMemberName != null && rawMemberName is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawMethodStr = json['paymentMethod'];
    if (rawMethodStr != null && rawMethodStr is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
    final paymentMethod = rawMethodStr != null
        ? _parsePaymentMethod(rawMethodStr as String)
        : null;

    final rawNote = json['note'];
    if (rawNote != null && rawNote is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawReversesId = json['reversesTransactionId'];
    if (rawReversesId != null && rawReversesId is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final rawReversedById = json['reversedByTransactionId'];
    if (rawReversedById != null && rawReversedById is! String) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    return TransactionRecord(
      id: id,
      kind: kind,
      title: title,
      occurredAt: occurredAt,
      amount: Money.paisa(amountPaisa),
      status: status,
      memberId: rawMemberId as String?,
      memberName: rawMemberName as String?,
      paymentMethod: paymentMethod,
      note: rawNote as String?,
      reversesTransactionId: rawReversesId as String?,
      reversedByTransactionId: rawReversedById as String?,
    );
  }

  static ActivityKind _parseActivityKind(String kind) {
    return switch (kind) {
      'contribution' => ActivityKind.contribution,
      'interest' => ActivityKind.interest,
      'expense' => ActivityKind.expense,
      'withdrawal' => ActivityKind.withdrawal,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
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

  static Exception _mapTransactionError(ApiException e) => switch (e.code) {
    'invalid_transaction_input' => const TransactionRecordingException(
      TransactionRecordingErrorCode.invalidInput,
    ),
    'transaction_not_found' => const TransactionRecordingException(
      TransactionRecordingErrorCode.notFound,
    ),
    'transaction_not_reversible' => const TransactionRecordingException(
      TransactionRecordingErrorCode.notReversible,
    ),
    'transaction_already_reversed' => const TransactionRecordingException(
      TransactionRecordingErrorCode.alreadyReversed,
    ),
    // insufficient_balance and others surface as ApiException via mapper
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
