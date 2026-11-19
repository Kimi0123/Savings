import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/activity_item.dart';
import '../../domain/entities/balance_history_point.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/entities/upcoming_deadline.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// API-backed implementation of [DashboardRepository].
class ApiDashboardRepository implements DashboardRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  const ApiDashboardRepository({required this.client});

  ApiClient get _client => client;

  @override
  Future<DashboardSummary> getDashboardSummary({
    required String groupId,
  }) async {
    try {
      final json = await _client.get('/groups/$groupId/dashboard');
      return _mapSummary(json);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  DashboardSummary _mapSummary(Map<String, dynamic> json) {
    try {
      final groupName = json['groupName'] as String;

      // YYYY-MM-DD calendar dates — parse components directly, no TZ shift.
      final periodStart = _parseCalendarDate(json['periodStart'] as String);
      final dueDate = _parseCalendarDate(json['dueDate'] as String);

      final verifiedBalancePaisa = _requireInt(json['verifiedBalancePaisa']);
      final pendingAmountPaisa = _requireInt(json['pendingAmountPaisa']);
      final monthlyTargetPaisa = _requireInt(json['monthlyTargetPaisa']);
      final verifiedThisPeriodPaisa = _requireInt(
        json['verifiedThisPeriodPaisa'],
      );

      final membersRaw = json['members'];
      if (membersRaw is! List) {
        throw const FormatException('members must be a list');
      }
      final members = membersRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('member item must be an object');
        }
        return _mapMemberStatus(item);
      }).toList();

      final activityRaw = json['recentActivity'];
      if (activityRaw is! List) {
        throw const FormatException('recentActivity must be a list');
      }
      final recentActivity = activityRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('activity item must be an object');
        }
        return _mapActivityItem(item);
      }).toList();

      final deadlinesRaw = json['upcomingDeadlines'];
      if (deadlinesRaw is! List) {
        throw const FormatException('upcomingDeadlines must be a list');
      }
      final upcomingDeadlines = deadlinesRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('deadline item must be an object');
        }
        return _mapUpcomingDeadline(item);
      }).toList();

      final historyRaw = json['balanceHistory'];
      if (historyRaw is! List) {
        throw const FormatException('balanceHistory must be a list');
      }
      final balanceHistory = historyRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('balance history item must be an object');
        }
        return _mapBalanceHistoryPoint(item);
      }).toList();

      // lastReconciledAt: nullable YYYY-MM-DD calendar date string.
      final lastReconciledAtRaw = json['lastReconciledAt'];
      final DateTime? lastReconciledAt = lastReconciledAtRaw is String
          ? _parseCalendarDate(lastReconciledAtRaw)
          : null;

      // lastReconciliationDifferencePaisa: nullable int.
      final lastDiffRaw = json['lastReconciliationDifferencePaisa'];
      final Money? lastReconciliationDifference = lastDiffRaw is int
          ? Money.paisa(lastDiffRaw)
          : null;

      return DashboardSummary(
        groupName: groupName,
        periodStart: periodStart,
        dueDate: dueDate,
        verifiedBalance: Money.paisa(verifiedBalancePaisa),
        pendingAmount: Money.paisa(pendingAmountPaisa),
        monthlyTarget: Money.paisa(monthlyTargetPaisa),
        verifiedThisPeriod: Money.paisa(verifiedThisPeriodPaisa),
        members: members,
        recentActivity: recentActivity,
        upcomingDeadlines: upcomingDeadlines,
        balanceHistory: balanceHistory,
        lastReconciledAt: lastReconciledAt,
        lastReconciliationDifference: lastReconciliationDifference,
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

  MemberPaymentStatus _mapMemberStatus(Map<String, dynamic> json) {
    final memberId = json['memberId'] as String;
    final displayName = json['displayName'] as String;
    final expectedAmountPaisa = _requireInt(json['expectedAmountPaisa']);
    final statusStr = json['status'] as String;
    final status = PaymentStatus.values.byName(statusStr);
    return MemberPaymentStatus(
      memberId: memberId,
      displayName: displayName,
      expectedAmount: Money.paisa(expectedAmountPaisa),
      status: status,
    );
  }

  ActivityItem _mapActivityItem(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final kindStr = json['kind'] as String;
    final kind = ActivityKind.values.byName(kindStr);
    final title = json['title'] as String;
    // occurredAt is an ISO-8601 UTC instant — parse to UTC DateTime.
    final occurredAt = parseUtcInstant(json['occurredAt'] as String);
    final amountPaisa = _requireInt(json['amountPaisa']);
    final statusStr = json['status'] as String;
    final status = PaymentStatus.values.byName(statusStr);
    final signedAmountPaisa = _requireInt(json['signedAmountPaisa']);
    return ActivityItem(
      id: id,
      kind: kind,
      title: title,
      occurredAt: occurredAt,
      amount: Money.paisa(amountPaisa),
      status: status,
      signedAmountValue: Money.paisa(signedAmountPaisa),
    );
  }

  UpcomingDeadline _mapUpcomingDeadline(Map<String, dynamic> json) {
    final title = json['title'] as String;
    final dueDate = _parseCalendarDate(json['dueDate'] as String);
    final outstandingMemberCount = _requireInt(json['outstandingMemberCount']);
    return UpcomingDeadline(
      title: title,
      dueDate: dueDate,
      outstandingMemberCount: outstandingMemberCount,
    );
  }

  BalanceHistoryPoint _mapBalanceHistoryPoint(Map<String, dynamic> json) {
    // month is YYYY-MM — parse to DateTime(y, m, 1).
    final monthStr = json['month'] as String;
    final parts = monthStr.split('-');
    if (parts.length != 2) {
      throw const FormatException('month must be YYYY-MM');
    }
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final month = DateTime(y, m, 1);
    final balancePaisa = _requireInt(json['verifiedBalanceAtMonthEndPaisa']);
    final isCurrentMonth = json['isCurrentMonth'] as bool;
    return BalanceHistoryPoint(
      month: month,
      verifiedBalanceAtMonthEnd: Money.paisa(balancePaisa),
      isCurrentMonth: isCurrentMonth,
    );
  }

  /// Parses a `YYYY-MM-DD` calendar date string to `DateTime(y, m, d)`.
  ///
  /// Uses calendar components directly with no timezone conversion —
  /// the server always stores dates as wall-clock Nepal dates.
  static DateTime _parseCalendarDate(String raw) {
    final parts = raw.split('-');
    if (parts.length != 3) {
      throw FormatException('expected YYYY-MM-DD, got $raw');
    }
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final d = int.parse(parts[2]);
    return DateTime(y, m, d);
  }

  static int _requireInt(dynamic value) {
    if (value is int) return value;
    throw FormatException('expected int, got $value');
  }

  Object _mapException(ApiException e) {
    return switch (e.code) {
      'forbidden' => const PermissionDeniedException(),
      'group_not_found' => const GroupAccessException(),
      _ => ApiErrorMapper.map(e),
    };
  }
}
