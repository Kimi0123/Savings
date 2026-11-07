import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/activity_item.dart';
import '../../domain/entities/balance_history_point.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/entities/upcoming_deadline.dart';
import '../../domain/repositories/dashboard_repository.dart';

export '../../../../core/mock/mock_ledger_data.dart' show MockLedgerEntry;

/// Mock data; replaced by an API-backed repository later.
///
/// Obligation views (member statuses, contribution target, and period
/// contribution progress) use the active roster. Ledger views retain every
/// recorded entry, including contributions made by members who have left.
class MockDashboardRepository implements DashboardRepository {
  /// Artificial delay simulating network latency.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;
  final String? Function()? currentUserId;

  /// Creates a [MockDashboardRepository].
  MockDashboardRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
    String? Function()? currentUserId,
  }) : groups = groups ?? kMockGroups,
       currentUserId = currentUserId ?? (() => 'u-demo');

  @override
  Future<DashboardSummary> getDashboardSummary({
    required String groupId,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final ledger = groupData.entries;
    final roster = groupData.activeRoster;

    // -----------------------------------------------------------------------
    // 1. Member statuses for the current period — single derivation path.
    //    For each roster member, find their most recent contribution entry
    //    dated within the period. No entry -> notSubmitted.
    // -----------------------------------------------------------------------
    final activeMembers = roster.map((r) {
      final periodEntry = ledger
          .where(
            (e) =>
                e.memberId == r.id &&
                e.kind == ActivityKind.contribution &&
                !e.occurredAt.isBefore(kMockPeriodStart),
          )
          .toList();
      periodEntry.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      final status = periodEntry.isEmpty
          ? PaymentStatus.notSubmitted
          : periodEntry.first.status;
      final isViewer = r.userId != null && r.userId == currentUserId?.call();
      final displayName = isViewer ? '${r.name} (you)' : r.name;
      return MemberPaymentStatus(
        memberId: r.id,
        displayName: displayName,
        expectedAmount: Money.paisa(r.expectedPaisa),
        status: status,
      );
    }).toList();

    // -----------------------------------------------------------------------
    // 2. Financial summaries — derived entirely from [ledger].
    // -----------------------------------------------------------------------

    // verifiedBalance: signed cumulative sum of all verified entries.
    var totalVerifiedPaisa = 0;
    for (final e in ledger) {
      if (e.status != PaymentStatus.verified) continue;
      if (e.kind.isOutflow) {
        totalVerifiedPaisa -= e.magnitudePaisa;
      } else {
        totalVerifiedPaisa += e.magnitudePaisa;
      }
    }

    // pendingAmount: sum of pending inflow magnitudes (never affects balance).
    var pendingPaisa = 0;
    for (final e in ledger) {
      if (e.status == PaymentStatus.pendingVerification && !e.kind.isOutflow) {
        pendingPaisa += e.magnitudePaisa;
      }
    }

    // verifiedThisPeriod: verified contribution inflows in the active period.
    var verifiedThisPeriodPaisa = 0;
    final activeMemberIds = roster.map((member) => member.id).toSet();
    for (final e in ledger) {
      if (e.status == PaymentStatus.verified &&
          e.kind == ActivityKind.contribution &&
          activeMemberIds.contains(e.memberId) &&
          !e.occurredAt.isBefore(kMockPeriodStart)) {
        verifiedThisPeriodPaisa += e.magnitudePaisa;
      }
    }

    // monthlyTarget: sum of all roster expected amounts.
    final monthlyTargetPaisa = roster.fold<int>(
      0,
      (acc, r) => acc + r.expectedPaisa,
    );

    // -----------------------------------------------------------------------
    // 3. recentActivity: newest 5 entries descending (pending included).
    // -----------------------------------------------------------------------
    final sorted = [...ledger]
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final recentActivity = sorted
        .take(5)
        .map(
          (e) => ActivityItem(
            id: e.id,
            kind: e.kind,
            title: e.title,
            occurredAt: e.occurredAt,
            amount: Money.paisa(e.magnitudePaisa),
            status: e.status,
          ),
        )
        .toList();

    // -----------------------------------------------------------------------
    // 4. upcomingDeadlines.
    // -----------------------------------------------------------------------
    final novOutstanding = activeMembers
        .where((m) => m.status != PaymentStatus.verified)
        .length;
    final dueDate = DateTime(
      kMockPeriodStart.year,
      kMockPeriodStart.month,
      groupData.dueDay,
    );
    final upcomingDeadlines = [
      UpcomingDeadline(
        title: 'November contributions',
        dueDate: dueDate,
        outstandingMemberCount: novOutstanding,
      ),
      UpcomingDeadline(
        title: 'December contributions',
        dueDate: DateTime(
          kMockPeriodStart.year,
          kMockPeriodStart.month + 1,
          groupData.dueDay,
        ),
        outstandingMemberCount: roster.length,
      ),
    ];

    // -----------------------------------------------------------------------
    // 5. balanceHistory: one point per calendar month from earliest entry
    //    through the period month. Pending entries never contribute.
    // -----------------------------------------------------------------------
    final balanceHistory = _buildBalanceHistory(ledger);

    return DashboardSummary(
      groupName: groupData.name,
      periodStart: kMockPeriodStart,
      dueDate: dueDate,
      verifiedBalance: Money.paisa(totalVerifiedPaisa),
      pendingAmount: Money.paisa(pendingPaisa),
      monthlyTarget: Money.paisa(monthlyTargetPaisa),
      verifiedThisPeriod: Money.paisa(verifiedThisPeriodPaisa),
      members: activeMembers,
      recentActivity: recentActivity,
      upcomingDeadlines: upcomingDeadlines,
      balanceHistory: balanceHistory,
    );
  }

  /// Builds month-end cumulative balance history from [ledger].
  ///
  /// Scans from the earliest entry month through [kMockPeriodStart]'s month,
  /// accumulating only verified entries. Returns one [BalanceHistoryPoint]
  /// per calendar month in ascending order.
  static List<BalanceHistoryPoint> _buildBalanceHistory(
    List<MockLedgerEntry> ledger,
  ) {
    if (ledger.isEmpty) return [];

    // Find earliest month in the ledger (any status).
    var earliest = ledger.first.occurredAt;
    for (final e in ledger) {
      if (e.occurredAt.isBefore(earliest)) earliest = e.occurredAt;
    }
    final startMonth = DateTime(earliest.year, earliest.month);
    final endMonth = DateTime(kMockPeriodStart.year, kMockPeriodStart.month);

    // Build a sorted list of months from startMonth to endMonth (inclusive).
    final months = <DateTime>[];
    var cursor = startMonth;
    while (!cursor.isAfter(endMonth)) {
      months.add(cursor);
      // Advance by one month.
      final next = cursor.month == 12
          ? DateTime(cursor.year + 1, 1)
          : DateTime(cursor.year, cursor.month + 1);
      cursor = next;
    }

    // Cumulative scan of verified entries sorted by date.
    final verifiedSorted =
        ledger.where((e) => e.status == PaymentStatus.verified).toList()
          ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));

    var cumulativePaisa = 0;
    var entryIdx = 0;
    final history = <BalanceHistoryPoint>[];

    for (final month in months) {
      final nextMonth = month.month == 12
          ? DateTime(month.year + 1, 1)
          : DateTime(month.year, month.month + 1);

      // Accumulate all verified entries that fall within this month.
      while (entryIdx < verifiedSorted.length &&
          verifiedSorted[entryIdx].occurredAt.isBefore(nextMonth)) {
        final e = verifiedSorted[entryIdx];
        if (e.kind.isOutflow) {
          cumulativePaisa -= e.magnitudePaisa;
        } else {
          cumulativePaisa += e.magnitudePaisa;
        }
        entryIdx++;
      }

      history.add(
        BalanceHistoryPoint(
          month: month,
          verifiedBalanceAtMonthEnd: Money.paisa(cumulativePaisa),
          isCurrentMonth:
              month.year == kMockPeriodStart.year &&
              month.month == kMockPeriodStart.month,
        ),
      );
    }

    return history;
  }
}
