/// Contract and mapping tests for [DashboardRepository] implementations.
///
/// Verifies DTO parsing strictness, error code mapping, field completeness
/// and leak protection for [ApiDashboardRepository].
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
import 'package:broke_travelers/features/dashboard/data/repositories/api_dashboard_repository.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiDashboardRepository _makeApiRepo(
  Future<http.Response> Function(http.Request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiDashboardRepository(client: client);
}

ApiDashboardRepository _makeApiRepoError(String code, {int status = 400}) {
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

Map<String, dynamic> _dashboardJson({
  String groupName = 'Sagarmatha Bachat',
  String periodStart = '2026-11-01',
  String dueDate = '2026-11-15',
  int verifiedBalancePaisa = 730000,
  int pendingAmountPaisa = 70000,
  int monthlyTargetPaisa = 420000,
  int verifiedThisPeriodPaisa = 210000,
  int remainingToTargetPaisa = 210000,
  int verifiedMemberCount = 3,
  int totalMemberCount = 6,
  String? lastReconciledAt,
  int? lastReconciliationDifferencePaisa,
  String? lastReconciliationStatus,
}) {
  return {
    'groupName': groupName,
    'periodStart': periodStart,
    'dueDate': dueDate,
    'verifiedBalancePaisa': verifiedBalancePaisa,
    'pendingAmountPaisa': pendingAmountPaisa,
    'monthlyTargetPaisa': monthlyTargetPaisa,
    'verifiedThisPeriodPaisa': verifiedThisPeriodPaisa,
    'remainingToTargetPaisa': remainingToTargetPaisa,
    'verifiedMemberCount': verifiedMemberCount,
    'totalMemberCount': totalMemberCount,
    'members': <dynamic>[],
    'recentActivity': <dynamic>[],
    'upcomingDeadlines': <dynamic>[],
    'balanceHistory': <dynamic>[],
    'openApprovalsCount': 0,
    'needsYourVote': false,
    'lastReconciledAt': lastReconciledAt,
    'lastReconciliationDifferencePaisa': lastReconciliationDifferencePaisa,
    'lastReconciliationStatus': lastReconciliationStatus,
  };
}

void main() {
  // ── DTO mapping ────────────────────────────────────────────────────────────

  group('ApiDashboardRepository — DTO mapping', () {
    test('getDashboardSummary maps scalar fields correctly', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode(_dashboardJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final summary = await repo.getDashboardSummary(groupId: 'g1');

      expect(summary.groupName, 'Sagarmatha Bachat');
      expect(summary.periodStart, DateTime(2026, 11, 1));
      expect(summary.dueDate, DateTime(2026, 11, 15));
      expect(summary.verifiedBalance, const Money.paisa(730000));
      expect(summary.pendingAmount, const Money.paisa(70000));
      expect(summary.monthlyTarget, const Money.paisa(420000));
      expect(summary.verifiedThisPeriod, const Money.paisa(210000));
      expect(summary.members, isEmpty);
      expect(summary.recentActivity, isEmpty);
      expect(summary.upcomingDeadlines, isEmpty);
      expect(summary.balanceHistory, isEmpty);
      expect(summary.lastReconciledAt, isNull);
      expect(summary.lastReconciliationDifference, isNull);
    });

    test('lastReconciledAt parsed as calendar date when present', () async {
      final repo = _makeApiRepo((_) async {
        return http.Response(
          jsonEncode(
            _dashboardJson(
              lastReconciledAt: '2026-11-10',
              lastReconciliationDifferencePaisa: 10000,
              lastReconciliationStatus: 'mismatch',
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final summary = await repo.getDashboardSummary(groupId: 'g1');
      expect(summary.lastReconciledAt, DateTime(2026, 11, 10));
      expect(summary.lastReconciliationDifference, const Money.paisa(10000));
    });

    test('members are mapped with payment status and amount', () async {
      final repo = _makeApiRepo((_) async {
        final json = _dashboardJson();
        json['members'] = [
          {
            'memberId': 'm1',
            'displayName': 'Nirvan (you)',
            'expectedAmountPaisa': 70000,
            'status': 'verified',
            'isCurrentUser': true,
          },
          {
            'memberId': 'm2',
            'displayName': 'Sita',
            'expectedAmountPaisa': 70000,
            'status': 'notSubmitted',
            'isCurrentUser': false,
          },
        ];
        return http.Response(
          jsonEncode(json),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final summary = await repo.getDashboardSummary(groupId: 'g1');
      expect(summary.members, hasLength(2));
      expect(summary.members[0].status, PaymentStatus.verified);
      expect(summary.members[0].expectedAmount, const Money.paisa(70000));
      expect(summary.members[1].status, PaymentStatus.notSubmitted);
    });

    test('recentActivity maps occurredAt as UTC instant', () async {
      final repo = _makeApiRepo((_) async {
        final json = _dashboardJson();
        json['recentActivity'] = [
          {
            'id': 'act-1',
            'kind': 'contribution',
            'title': 'Nov contribution',
            'occurredAt': '2026-11-01T12:00:00.000Z',
            'amountPaisa': 70000,
            'status': 'verified',
            'signedAmountPaisa': 70000,
          },
        ];
        return http.Response(
          jsonEncode(json),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final summary = await repo.getDashboardSummary(groupId: 'g1');
      expect(summary.recentActivity, hasLength(1));
      final item = summary.recentActivity.first;
      expect(item.id, 'act-1');
      expect(item.occurredAt.isUtc, isTrue);
      expect(item.amount, const Money.paisa(70000));
      expect(item.signedAmountValue, const Money.paisa(70000));
    });

    test('upcomingDeadlines maps title, dueDate, outstandingCount', () async {
      final repo = _makeApiRepo((_) async {
        final json = _dashboardJson();
        json['upcomingDeadlines'] = [
          {
            'title': 'November contributions',
            'dueDate': '2026-11-15',
            'outstandingMemberCount': 3,
          },
        ];
        return http.Response(
          jsonEncode(json),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final summary = await repo.getDashboardSummary(groupId: 'g1');
      expect(summary.upcomingDeadlines, hasLength(1));
      final d = summary.upcomingDeadlines.first;
      expect(d.title, 'November contributions');
      expect(d.dueDate, DateTime(2026, 11, 15));
      expect(d.outstandingMemberCount, 3);
    });

    test('balanceHistory maps month as first-day DateTime', () async {
      final repo = _makeApiRepo((_) async {
        final json = _dashboardJson();
        json['balanceHistory'] = [
          {
            'month': '2026-10',
            'verifiedBalanceAtMonthEndPaisa': 500000,
            'isCurrentMonth': false,
          },
          {
            'month': '2026-11',
            'verifiedBalanceAtMonthEndPaisa': 730000,
            'isCurrentMonth': true,
          },
        ];
        return http.Response(
          jsonEncode(json),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final summary = await repo.getDashboardSummary(groupId: 'g1');
      expect(summary.balanceHistory, hasLength(2));
      expect(summary.balanceHistory[0].month, DateTime(2026, 10, 1));
      expect(
        summary.balanceHistory[0].verifiedBalanceAtMonthEnd,
        const Money.paisa(500000),
      );
      expect(summary.balanceHistory[1].isCurrentMonth, isTrue);
    });

    test(
      'throws invalid_response when verifiedBalancePaisa is a double',
      () async {
        final repo = _makeApiRepo((_) async {
          final json = _dashboardJson();
          json['verifiedBalancePaisa'] = 7300.5; // double — not allowed
          return http.Response(
            jsonEncode(json),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        expect(
          () => repo.getDashboardSummary(groupId: 'g1'),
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

    test(
      'throws invalid_response when amountPaisa in activity is a string',
      () async {
        final repo = _makeApiRepo((_) async {
          final json = _dashboardJson();
          json['recentActivity'] = [
            {
              'id': 'act-1',
              'kind': 'contribution',
              'title': 't',
              'occurredAt': '2026-11-01T12:00:00.000Z',
              'amountPaisa': '70000', // string — not allowed
              'status': 'verified',
              'signedAmountPaisa': 70000,
            },
          ];
          return http.Response(
            jsonEncode(json),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        expect(
          () => repo.getDashboardSummary(groupId: 'g1'),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test('getDashboardSummary — read carries NO Idempotency-Key', () async {
      late http.Request captured;
      final repo = _makeApiRepo((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_dashboardJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await repo.getDashboardSummary(groupId: 'g1');
      expect(captured.headers.containsKey('Idempotency-Key'), isFalse);
    });
  });

  // ── Error code mapping ─────────────────────────────────────────────────────

  group('ApiDashboardRepository — error code mapping', () {
    test('forbidden → PermissionDeniedException', () {
      final repo = _makeApiRepoError('forbidden', status: 403);
      expect(
        () => repo.getDashboardSummary(groupId: 'g1'),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('group_not_found → GroupAccessException', () {
      final repo = _makeApiRepoError('group_not_found', status: 404);
      expect(
        () => repo.getDashboardSummary(groupId: 'g1'),
        throwsA(isA<GroupAccessException>()),
      );
    });

    test('unmapped code → ApiException passthrough', () {
      final repo = _makeApiRepoError('dashboard_error', status: 500);
      expect(
        () => repo.getDashboardSummary(groupId: 'g1'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'dashboard_error'),
        ),
      );
    });

    test('exception message does not leak groupId', () async {
      final repo = _makeApiRepoError('forbidden', status: 403);
      try {
        await repo.getDashboardSummary(groupId: 'g-private-dash-id');
        fail('Should throw');
      } catch (e) {
        expect(e.toString().contains('g-private-dash-id'), isFalse);
      }
    });
  });
}
