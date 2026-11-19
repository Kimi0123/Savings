/// API-backed implementation of [ContributionsRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/contribution_obligation.dart';
import '../../domain/entities/contribution_period.dart';
import '../../domain/repositories/contributions_repository.dart';

/// Implementation of [ContributionsRepository] that communicates with the REST API.
class ApiContributionsRepository implements ContributionsRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  /// Creates an [ApiContributionsRepository] using [client].
  const ApiContributionsRepository({required this.client});

  ApiClient get _client => client;

  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async {
    try {
      final res = await _client.getList(
        '/groups/$groupId/contributions/periods',
      );
      final list = <ContributionPeriodSummary>[];
      for (final item in res) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        list.add(_mapSummary(item));
      }
      return list;
    } on ApiException catch (e) {
      throw ApiErrorMapper.map(e);
    }
  }

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async {
    try {
      final res = await _client.get(
        '/groups/$groupId/contributions/periods/$periodId',
      );
      return _mapDetail(res);
    } on ApiException catch (e) {
      if (e.code == 'period_not_found') {
        return null;
      }
      throw ApiErrorMapper.map(e);
    }
  }

  static ContributionPeriodSummary _mapSummary(Map<String, dynamic> json) {
    final id = _requireString(json, 'id');
    final monthRaw = _requireString(json, 'month');
    final dueDateRaw = _requireString(json, 'dueDate');

    final month = parseNptMonthInstant(monthRaw);
    final dueDate = parseNptDateInstant(dueDateRaw);

    final expectedTotalPaisa = _requirePaisa(json, 'expectedTotalPaisa');
    final verifiedReceivedPaisa = _requirePaisa(json, 'verifiedReceivedPaisa');
    final pendingTotalPaisa = _requirePaisa(json, 'pendingTotalPaisa');

    final obligatedCount = _requireInt(json, 'obligatedCount');
    final verifiedObligationCount = _requireInt(
      json,
      'verifiedObligationCount',
    );
    if (obligatedCount < 0 || verifiedObligationCount < 0) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final isCurrent = _requireBool(json, 'isCurrent');
    final aggregateStatusRaw = _requireString(json, 'aggregateStatus');
    final aggregateStatus = _parsePaymentStatus(aggregateStatusRaw);

    return ContributionPeriodSummary(
      id: id,
      month: month,
      dueDate: dueDate,
      expectedTotal: Money.paisa(expectedTotalPaisa),
      verifiedReceived: Money.paisa(verifiedReceivedPaisa),
      pendingTotal: Money.paisa(pendingTotalPaisa),
      obligatedCount: obligatedCount,
      verifiedObligationCount: verifiedObligationCount,
      isCurrent: isCurrent,
      aggregateStatus: aggregateStatus,
    );
  }

  static ContributionPeriodDetail _mapDetail(Map<String, dynamic> json) {
    final summaryJson = _requireMap(json, 'summary');
    final summary = _mapSummary(summaryJson);

    final rawObligations = json['obligations'];
    if (rawObligations is! List) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }

    final obligations = <ContributionObligation>[];
    for (final item in rawObligations) {
      if (item is! Map<String, dynamic>) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      obligations.add(_mapObligation(item));
    }

    return ContributionPeriodDetail(
      summary: summary,
      obligations: List.unmodifiable(obligations),
    );
  }

  static ContributionObligation _mapObligation(Map<String, dynamic> json) {
    final memberId = _requireString(json, 'memberId');
    final memberName = _requireString(json, 'memberName');
    final isCurrentUser = _requireBool(json, 'isCurrentUser');
    final expectedPaisa = _requirePaisa(json, 'expectedPaisa');
    final paidPaisa = _requirePaisa(json, 'paidPaisa');
    final statusRaw = _requireString(json, 'status');
    final status = _parsePaymentStatus(statusRaw);

    final recordedAtRaw = json['recordedAt'];
    DateTime? recordedAt;
    if (recordedAtRaw != null) {
      if (recordedAtRaw is! String) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      recordedAt = parseUtcInstant(recordedAtRaw);
    }

    return ContributionObligation(
      memberId: memberId,
      memberName: memberName,
      isCurrentUser: isCurrentUser,
      expected: Money.paisa(expectedPaisa),
      paid: Money.paisa(paidPaisa),
      status: status,
      recordedAt: recordedAt,
    );
  }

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

  static int _requireInt(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v is! int) {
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

  static Map<String, dynamic> _requireMap(
    Map<String, dynamic> json,
    String key,
  ) {
    final v = json[key];
    if (v is! Map<String, dynamic>) {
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

  static PaymentStatus _parsePaymentStatus(String status) {
    return switch (status) {
      'notSubmitted' => PaymentStatus.notSubmitted,
      'pendingVerification' => PaymentStatus.pendingVerification,
      'verified' => PaymentStatus.verified,
      'rejected' => PaymentStatus.rejected,
      'overdue' => PaymentStatus.overdue,
      _ => throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      ),
    };
  }
}
