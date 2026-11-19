import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/error/report_range_exception.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/report_entities.dart';
import '../../domain/repositories/reports_repository.dart';

/// API-backed implementation of [ReportsRepository].
class ApiReportsRepository implements ReportsRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  const ApiReportsRepository({required this.client});

  ApiClient get _client => client;

  static int _requireInt(dynamic value, String fieldName) {
    if (value is! int) {
      throw FormatException('$fieldName must be an int');
    }
    return value;
  }

  @override
  Future<MonthlyReport> getMonthlyReport({
    required String groupId,
    required DateTime month,
  }) async {
    try {
      final monthStr = serializeMonth(month);
      final res = await _client.get(
        '/groups/$groupId/reports/monthly',
        queryParameters: {'month': monthStr},
      );
      return _mapMonthlyReport(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<MemberReport> getMemberReport({
    required String groupId,
    required DateTime month,
  }) async {
    try {
      final monthStr = serializeMonth(month);
      final res = await _client.get(
        '/groups/$groupId/reports/members',
        queryParameters: {'month': monthStr},
      );
      return _mapMemberReport(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<AnnualReport> getAnnualReport({
    required String groupId,
    required int year,
    required DateTime lastMonth,
  }) async {
    try {
      final res = await _client.get(
        '/groups/$groupId/reports/annual',
        queryParameters: {'year': '$year'},
      );
      return _mapAnnualReport(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<OutflowReport> getOutflowReport({
    required String groupId,
    required int year,
    required ActivityKind kind,
  }) async {
    if (!kind.isOutflow) {
      throw const ReportRangeException();
    }
    final path = kind == ActivityKind.expense
        ? '/groups/$groupId/reports/expenses'
        : '/groups/$groupId/reports/withdrawals';
    try {
      final res = await _client.get(path, queryParameters: {'year': '$year'});
      return _mapOutflowReport(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  MonthlyReport _mapMonthlyReport(Map<String, dynamic> json) {
    try {
      final monthStr = json['month'] as String;
      final parsedMonth = DateTime.parse('$monthStr-01');
      final month = DateTime(parsedMonth.year, parsedMonth.month, 1);

      final openingPaisa = _requireInt(json['openingPaisa'], 'openingPaisa');
      final contributionsPaisa = _requireInt(
        json['contributionsPaisa'],
        'contributionsPaisa',
      );
      final interestPaisa = _requireInt(json['interestPaisa'], 'interestPaisa');
      final expensesPaisa = _requireInt(json['expensesPaisa'], 'expensesPaisa');
      final withdrawalsPaisa = _requireInt(
        json['withdrawalsPaisa'],
        'withdrawalsPaisa',
      );
      final closingPaisa = _requireInt(json['closingPaisa'], 'closingPaisa');
      final pendingPaisa = _requireInt(json['pendingPaisa'], 'pendingPaisa');
      final obligatedCount = _requireInt(
        json['obligatedCount'],
        'obligatedCount',
      );
      final verifiedCount = _requireInt(json['verifiedCount'], 'verifiedCount');
      final expectedTotalPaisa = _requireInt(
        json['expectedTotalPaisa'],
        'expectedTotalPaisa',
      );
      final outstandingPaisa = _requireInt(
        json['outstandingPaisa'],
        'outstandingPaisa',
      );

      return MonthlyReport(
        month: month,
        opening: Money.paisa(openingPaisa),
        contributions: Money.paisa(contributionsPaisa),
        interest: Money.paisa(interestPaisa),
        expenses: Money.paisa(expensesPaisa),
        withdrawals: Money.paisa(withdrawalsPaisa),
        closing: Money.paisa(closingPaisa),
        pending: Money.paisa(pendingPaisa),
        obligatedCount: obligatedCount,
        verifiedCount: verifiedCount,
        expectedTotal: Money.paisa(expectedTotalPaisa),
        outstanding: Money.paisa(outstandingPaisa),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
  }

  MemberReport _mapMemberReport(Map<String, dynamic> json) {
    try {
      final monthStr = json['month'] as String;
      final parsedMonth = DateTime.parse('$monthStr-01');
      final month = DateTime(parsedMonth.year, parsedMonth.month, 1);

      final expectedTotalPaisa = _requireInt(
        json['expectedTotalPaisa'],
        'expectedTotalPaisa',
      );
      final verifiedTotalPaisa = _requireInt(
        json['verifiedTotalPaisa'],
        'verifiedTotalPaisa',
      );
      final pendingTotalPaisa = _requireInt(
        json['pendingTotalPaisa'],
        'pendingTotalPaisa',
      );
      final outstandingTotalPaisa = _requireInt(
        json['outstandingTotalPaisa'],
        'outstandingTotalPaisa',
      );

      final rawRows = json['rows'];
      if (rawRows is! List) {
        throw const FormatException('rows must be a List');
      }

      final rows = rawRows.map((r) {
        if (r is! Map<String, dynamic>) {
          throw const FormatException('row must be a Map');
        }
        final memberId = r['memberId'] as String;
        final name = r['name'] as String;
        final expectedPaisa = _requireInt(r['expectedPaisa'], 'expectedPaisa');
        final verifiedPaisa = _requireInt(r['verifiedPaisa'], 'verifiedPaisa');
        final rawPending = r['pendingPaisa'];
        final int? pendingPaisa;
        if (rawPending != null) {
          if (rawPending is! int) {
            throw const FormatException('pendingPaisa must be int or null');
          }
          pendingPaisa = rawPending;
        } else {
          pendingPaisa = null;
        }
        final outstandingPaisa = _requireInt(
          r['outstandingPaisa'],
          'outstandingPaisa',
        );
        final status = PaymentStatus.values.byName(r['status'] as String);

        return MemberReportRow(
          memberId: memberId,
          name: name,
          expected: Money.paisa(expectedPaisa),
          verified: Money.paisa(verifiedPaisa),
          pending: pendingPaisa != null
              ? Money.paisa(pendingPaisa)
              : const Money.paisa(0),
          outstanding: Money.paisa(outstandingPaisa),
          status: status,
        );
      }).toList();

      return MemberReport(
        month: month,
        rows: rows,
        expectedTotal: Money.paisa(expectedTotalPaisa),
        verifiedTotal: Money.paisa(verifiedTotalPaisa),
        pendingTotal: Money.paisa(pendingTotalPaisa),
        outstandingTotal: Money.paisa(outstandingTotalPaisa),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
  }

  AnnualReport _mapAnnualReport(Map<String, dynamic> json) {
    try {
      final year = _requireInt(json['year'], 'year');

      final contributionsPaisa = _requireInt(
        json['contributionsPaisa'],
        'contributionsPaisa',
      );
      final interestPaisa = _requireInt(json['interestPaisa'], 'interestPaisa');
      final expensesPaisa = _requireInt(json['expensesPaisa'], 'expensesPaisa');
      final withdrawalsPaisa = _requireInt(
        json['withdrawalsPaisa'],
        'withdrawalsPaisa',
      );
      final netPaisa = _requireInt(json['netPaisa'], 'netPaisa');
      final closingPaisa = _requireInt(json['closingPaisa'], 'closingPaisa');

      final rawMonths = json['months'];
      if (rawMonths is! List) {
        throw const FormatException('months must be a List');
      }

      final months = rawMonths.map((m) {
        if (m is! Map<String, dynamic>) {
          throw const FormatException('month row must be a Map');
        }
        final monthStr = m['month'] as String;
        final parsedMonth = DateTime.parse('$monthStr-01');
        final month = DateTime(parsedMonth.year, parsedMonth.month, 1);

        final mContrib = _requireInt(
          m['contributionsPaisa'],
          'm contributionsPaisa',
        );
        final mInterest = _requireInt(m['interestPaisa'], 'm interestPaisa');
        final mExpenses = _requireInt(m['expensesPaisa'], 'm expensesPaisa');
        final mWithdrawals = _requireInt(
          m['withdrawalsPaisa'],
          'm withdrawalsPaisa',
        );
        final mNet = _requireInt(m['netPaisa'], 'm netPaisa');
        final mClosing = _requireInt(m['closingPaisa'], 'm closingPaisa');

        return AnnualMonthRow(
          month: month,
          contributions: Money.paisa(mContrib),
          interest: Money.paisa(mInterest),
          expenses: Money.paisa(mExpenses),
          withdrawals: Money.paisa(mWithdrawals),
          net: Money.paisa(mNet),
          closing: Money.paisa(mClosing),
        );
      }).toList();

      return AnnualReport(
        year: year,
        months: months,
        contributions: Money.paisa(contributionsPaisa),
        interest: Money.paisa(interestPaisa),
        expenses: Money.paisa(expensesPaisa),
        withdrawals: Money.paisa(withdrawalsPaisa),
        net: Money.paisa(netPaisa),
        closing: Money.paisa(closingPaisa),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
  }

  OutflowReport _mapOutflowReport(Map<String, dynamic> json) {
    try {
      final year = _requireInt(json['year'], 'year');
      final kind = ActivityKind.values.byName(json['kind'] as String);
      final totalPaisa = _requireInt(json['totalPaisa'], 'totalPaisa');

      final rawRows = json['rows'];
      if (rawRows is! List) {
        throw const FormatException('rows must be a List');
      }
      final rows = rawRows.map((r) {
        if (r is! Map<String, dynamic>) {
          throw const FormatException('outflow row must be a Map');
        }
        final id = r['id'] as String;
        final title = r['title'] as String;
        final parsedDate = DateTime.parse(r['date'] as String);
        final date = DateTime(
          parsedDate.year,
          parsedDate.month,
          parsedDate.day,
        );
        final amountPaisa = _requireInt(r['amountPaisa'], 'amountPaisa');
        final isReversed = r['isReversed'] as bool;
        final isReversal = r['isReversal'] as bool;

        return OutflowRow(
          id: id,
          title: title,
          date: date,
          amount: Money.paisa(amountPaisa),
          isReversed: isReversed,
          isReversal: isReversal,
        );
      }).toList();

      final rawMonthTotals = json['monthTotals'];
      if (rawMonthTotals is! List) {
        throw const FormatException('monthTotals must be a List');
      }
      final monthTotals = rawMonthTotals.map((mt) {
        if (mt is! Map<String, dynamic>) {
          throw const FormatException('month total must be a Map');
        }
        final monthStr = mt['month'] as String;
        final parsedMonth = DateTime.parse('$monthStr-01');
        final month = DateTime(parsedMonth.year, parsedMonth.month, 1);
        final mTotal = _requireInt(mt['totalPaisa'], 'month totalPaisa');

        return OutflowMonthTotal(month: month, total: Money.paisa(mTotal));
      }).toList();

      return OutflowReport(
        year: year,
        kind: kind,
        rows: rows,
        total: Money.paisa(totalPaisa),
        monthTotals: monthTotals,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
  }

  Object _mapException(ApiException e) {
    return switch (e.code) {
      'report_range_invalid' => const ReportRangeException(),
      'forbidden' => const PermissionDeniedException(),
      'group_not_found' => const GroupAccessException(),
      _ => ApiErrorMapper.map(e),
    };
  }
}
