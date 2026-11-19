/// Contract and mapping tests for [ReportsRepository] implementations.
///
/// Verifies DTO parsing strictness, error code mapping, and leak protection
/// for [ApiReportsRepository].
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
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/error/report_range_exception.dart';
import 'package:broke_travelers/features/reports/data/repositories/api_reports_repository.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiReportsRepository _makeApiRepo(
  Future<http.Response> Function(http.Request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiReportsRepository(client: client);
}

ApiReportsRepository _makeApiRepoError(String code, {int status = 400}) {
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

Map<String, dynamic> _monthlyReportJson({
  String month = '2026-11',
  int openingPaisa = 350000,
  int contributionsPaisa = 420000,
  int interestPaisa = 10000,
  int expensesPaisa = 50000,
  int withdrawalsPaisa = 0,
  int closingPaisa = 730000,
  int pendingPaisa = 70000,
  int obligatedCount = 6,
  int verifiedCount = 3,
  int expectedTotalPaisa = 420000,
  int outstandingPaisa = 210000,
}) {
  return {
    'month': month,
    'openingPaisa': openingPaisa,
    'contributionsPaisa': contributionsPaisa,
    'interestPaisa': interestPaisa,
    'expensesPaisa': expensesPaisa,
    'withdrawalsPaisa': withdrawalsPaisa,
    'closingPaisa': closingPaisa,
    'pendingPaisa': pendingPaisa,
    'obligatedCount': obligatedCount,
    'verifiedCount': verifiedCount,
    'expectedTotalPaisa': expectedTotalPaisa,
    'outstandingPaisa': outstandingPaisa,
  };
}

Map<String, dynamic> _annualReportJson({
  int year = 2026,
  int contributionsPaisa = 1200000,
  int interestPaisa = 20000,
  int expensesPaisa = 100000,
  int withdrawalsPaisa = 0,
  int netPaisa = 1120000,
  int closingPaisa = 1120000,
}) {
  return {
    'year': year,
    'contributionsPaisa': contributionsPaisa,
    'interestPaisa': interestPaisa,
    'expensesPaisa': expensesPaisa,
    'withdrawalsPaisa': withdrawalsPaisa,
    'netPaisa': netPaisa,
    'closingPaisa': closingPaisa,
    'months': <dynamic>[],
  };
}

Map<String, dynamic> _outflowReportJson({
  int year = 2026,
  String kind = 'expense',
  int totalPaisa = 100000,
}) {
  return {
    'year': year,
    'kind': kind,
    'totalPaisa': totalPaisa,
    'rows': <dynamic>[],
    'monthTotals': <dynamic>[],
  };
}

void main() {
  // ── Monthly report DTO mapping ─────────────────────────────────────────────

  group('ApiReportsRepository — monthly report DTO mapping', () {
    test('getMonthlyReport sends month=YYYY-MM query param', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_monthlyReportJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getMonthlyReport(groupId: 'g1', month: DateTime(2026, 11, 1));
      expect(captured.url.queryParameters['month'], '2026-11');
    });

    test('getMonthlyReport maps int paisa fields correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode(
            _monthlyReportJson(
              contributionsPaisa: 420000,
              expensesPaisa: 50000,
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final report = await repo.getMonthlyReport(
        groupId: 'g1',
        month: DateTime(2026, 11, 1),
      );
      expect(report.contributions, const Money.paisa(420000));
      expect(report.expenses, const Money.paisa(50000));
    });

    test(
      'getMonthlyReport throws invalid_response on double contribution paisa',
      () async {
        final repo = _makeApiRepo((_) async {
          final json = _monthlyReportJson();
          json['contributionsPaisa'] = 4200.5; // double — not allowed
          return http.Response(
            jsonEncode(json),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        expect(
          () => repo.getMonthlyReport(
            groupId: 'g1',
            month: DateTime(2026, 11, 1),
          ),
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

    test('getMonthlyReport throws invalid_response on string paisa', () async {
      final repo = _makeApiRepo((_) async {
        final json = _monthlyReportJson();
        json['expensesPaisa'] = '50000'; // string — not allowed
        return http.Response(
          jsonEncode(json),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      expect(
        () =>
            repo.getMonthlyReport(groupId: 'g1', month: DateTime(2026, 11, 1)),
        throwsA(isA<ApiException>()),
      );
    });
  });

  // ── Annual report DTO mapping ──────────────────────────────────────────────

  group('ApiReportsRepository — annual report DTO mapping', () {
    test('getAnnualReport sends year as query param', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_annualReportJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getAnnualReport(
        groupId: 'g1',
        year: 2026,
        lastMonth: DateTime(2026, 11),
      );
      expect(captured.url.queryParameters['year'], '2026');
    });

    test('getAnnualReport maps totals correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode(
            _annualReportJson(
              contributionsPaisa: 1200000,
              expensesPaisa: 100000,
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final report = await repo.getAnnualReport(
        groupId: 'g1',
        year: 2026,
        lastMonth: DateTime(2026, 11),
      );
      expect(report.contributions, const Money.paisa(1200000));
      expect(report.expenses, const Money.paisa(100000));
    });
  });

  // ── Outflow report ─────────────────────────────────────────────────────────

  group('ApiReportsRepository — outflow report', () {
    test('getOutflowReport(expense) calls /reports/expenses', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_outflowReportJson(kind: 'expense')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getOutflowReport(
        groupId: 'g1',
        year: 2026,
        kind: ActivityKind.expense,
      );
      expect(captured.url.path, contains('/reports/expenses'));
      expect(captured.url.queryParameters['year'], '2026');
    });

    test('getOutflowReport(withdrawal) calls /reports/withdrawals', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_outflowReportJson(kind: 'withdrawal')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getOutflowReport(
        groupId: 'g1',
        year: 2026,
        kind: ActivityKind.withdrawal,
      );
      expect(captured.url.path, contains('/reports/withdrawals'));
    });

    test(
      'getOutflowReport throws ReportRangeException for contribution kind',
      () async {
        final repo = _makeApiRepo(
          (_) async => http.Response(
            '{}',
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        expect(
          () => repo.getOutflowReport(
            groupId: 'g1',
            year: 2026,
            kind: ActivityKind.contribution,
          ),
          throwsA(isA<ReportRangeException>()),
        );
      },
    );

    test(
      'getOutflowReport throws ReportRangeException for interest kind',
      () async {
        final repo = _makeApiRepo(
          (_) async => http.Response(
            '{}',
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        expect(
          () => repo.getOutflowReport(
            groupId: 'g1',
            year: 2026,
            kind: ActivityKind.interest,
          ),
          throwsA(isA<ReportRangeException>()),
        );
      },
    );

    test('outflow read calls carry NO Idempotency-Key header', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_outflowReportJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getOutflowReport(
        groupId: 'g1',
        year: 2026,
        kind: ActivityKind.expense,
      );
      expect(captured.headers.containsKey('Idempotency-Key'), isFalse);
    });
  });

  // ── Error code mapping ─────────────────────────────────────────────────────

  group('ApiReportsRepository — error code mapping', () {
    test('report_range_invalid → ReportRangeException', () {
      final repo = _makeApiRepoError('report_range_invalid', status: 400);
      expect(
        () =>
            repo.getMonthlyReport(groupId: 'g1', month: DateTime(2026, 11, 1)),
        throwsA(isA<ReportRangeException>()),
      );
    });

    test('forbidden → PermissionDeniedException', () {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () =>
            repo.getMonthlyReport(groupId: 'g1', month: DateTime(2026, 11, 1)),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('group_not_found → GroupAccessException', () {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () =>
            repo.getMonthlyReport(groupId: 'g1', month: DateTime(2026, 11, 1)),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('unmapped code → ApiException passthrough', () {
      final repo = _makeApiRepoError('something_new', status: 400);
      expect(
        () =>
            repo.getMonthlyReport(groupId: 'g1', month: DateTime(2026, 11, 1)),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'something_new'),
        ),
      );
    });

    test('exception message does not leak groupId', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      try {
        await repo.getMonthlyReport(
          groupId: 'g-private-report-group',
          month: DateTime(2026, 11, 1),
        );
        fail('Should throw');
      } catch (e) {
        expect(e.toString().contains('g-private-report-group'), isFalse);
      }
    });
  });
}
