import '../../domain/entities/activity_item.dart';
import '../../domain/entities/balance_history_point.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/entities/upcoming_deadline.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

// ---------------------------------------------------------------------------
// Public ledger entry type — used by tests to inject custom entry lists.
// ---------------------------------------------------------------------------

/// A single raw ledger entry in the mock data store.
///
/// [magnitudePaisa] is always positive; sign is determined by [ActivityKind.isOutflow].
/// [memberId] links contribution entries to a member in the roster.
class MockLedgerEntry {
  /// Unique identifier for this entry.
  final String id;

  /// Category of financial activity.
  final ActivityKind kind;

  /// Human-readable description.
  final String title;

  /// Calendar date and time when this activity occurred.
  final DateTime occurredAt;

  /// Magnitude of the transaction in paisa — always positive.
  final int magnitudePaisa;

  /// Verification status of this entry.
  final PaymentStatus status;

  /// Member id linking this entry to a roster member (null for non-contributions).
  final String? memberId;

  /// Creates a [MockLedgerEntry].
  const MockLedgerEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.occurredAt,
    required this.magnitudePaisa,
    required this.status,
    this.memberId,
  });
}

// ---------------------------------------------------------------------------
// Private member roster — const, never changes.
// ---------------------------------------------------------------------------

class _RosterMember {
  final String id;
  final String displayName;
  final int expectedPaisa;

  const _RosterMember({
    required this.id,
    required this.displayName,
    required this.expectedPaisa,
  });
}

const List<_RosterMember> _roster = [
  _RosterMember(id: 'm1', displayName: 'Nirvan (you)', expectedPaisa: 70000),
  _RosterMember(id: 'm2', displayName: 'Sita', expectedPaisa: 70000),
  _RosterMember(id: 'm3', displayName: 'Ram', expectedPaisa: 70000),
  _RosterMember(id: 'm4', displayName: 'Hari', expectedPaisa: 70000),
];

// ---------------------------------------------------------------------------
// Period constants — derived from task specification.
// ---------------------------------------------------------------------------

final _periodStart = DateTime(2026, 11, 1);
final _dueDate = DateTime(2026, 11, 5);

// ---------------------------------------------------------------------------
// Default ledger entries — 14 entries, single source of truth.
// ---------------------------------------------------------------------------

final List<MockLedgerEntry> _defaultEntries = [
  // September 2026 — 4 contributions, all verified
  MockLedgerEntry(
    id: 'e01',
    kind: ActivityKind.contribution,
    title: "Nirvan's contribution",
    occurredAt: DateTime(2026, 9, 1),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm1',
  ),
  MockLedgerEntry(
    id: 'e02',
    kind: ActivityKind.contribution,
    title: "Sita's contribution",
    occurredAt: DateTime(2026, 9, 2),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm2',
  ),
  MockLedgerEntry(
    id: 'e03',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 9, 3),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm3',
  ),
  MockLedgerEntry(
    id: 'e04',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 9, 4),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm4',
  ),
  // October 2026 — 4 contributions, verified
  MockLedgerEntry(
    id: 'e05',
    kind: ActivityKind.contribution,
    title: "Nirvan's contribution",
    occurredAt: DateTime(2026, 10, 1),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm1',
  ),
  MockLedgerEntry(
    id: 'e06',
    kind: ActivityKind.contribution,
    title: "Sita's contribution",
    occurredAt: DateTime(2026, 10, 2),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm2',
  ),
  MockLedgerEntry(
    id: 'e07',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 10, 3),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm3',
  ),
  MockLedgerEntry(
    id: 'e08',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 10, 4),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm4',
  ),
  // October 2026 — bank interest, verified
  MockLedgerEntry(
    id: 'e09',
    kind: ActivityKind.interest,
    title: 'Bank interest',
    occurredAt: DateTime(2026, 10, 28),
    magnitudePaisa: 100 * 100,
    status: PaymentStatus.verified,
  ),
  // October 2026 — group expense, verified
  MockLedgerEntry(
    id: 'e10',
    kind: ActivityKind.expense,
    title: 'Group dinner',
    occurredAt: DateTime(2026, 10, 30),
    magnitudePaisa: 500 * 100,
    status: PaymentStatus.verified,
  ),
  // November 2026 — 3 verified, 1 pending
  MockLedgerEntry(
    id: 'e11',
    kind: ActivityKind.contribution,
    title: "Nirvan's contribution",
    occurredAt: DateTime(2026, 11, 1),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm1',
  ),
  MockLedgerEntry(
    id: 'e12',
    kind: ActivityKind.contribution,
    title: "Sita's contribution",
    occurredAt: DateTime(2026, 11, 2),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm2',
  ),
  MockLedgerEntry(
    id: 'e13',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 11, 3),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm3',
  ),
  MockLedgerEntry(
    id: 'e14',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 11, 4),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.pendingVerification,
    memberId: 'm4',
  ),
];

// ---------------------------------------------------------------------------
// Repository
// ---------------------------------------------------------------------------

/// Mock data; replaced by an API-backed repository later.
class MockDashboardRepository implements DashboardRepository {
  /// Artificial delay simulating network latency.
  final Duration latency;

  /// Optional ledger entry list override for testing.
  ///
  /// When omitted, [_defaultEntries] are used. All derived values — balance,
  /// member statuses, history — flow through the same single code path
  /// regardless of which entry list is active.
  final List<MockLedgerEntry>? entries;

  /// Creates a [MockDashboardRepository].
  const MockDashboardRepository({
    this.latency = const Duration(milliseconds: 400),
    this.entries,
  });

  @override
  Future<DashboardSummary> getDashboardSummary() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final ledger = entries ?? _defaultEntries;

    // -----------------------------------------------------------------------
    // 1. Member statuses for the current period — single derivation path.
    //    For each roster member, find their most recent contribution entry
    //    dated within the period. No entry → notSubmitted.
    // -----------------------------------------------------------------------
    final activeMembers = _roster.map((r) {
      final periodEntry = ledger
          .where(
            (e) =>
                e.memberId == r.id &&
                e.kind == ActivityKind.contribution &&
                !e.occurredAt.isBefore(_periodStart),
          )
          .toList();
      periodEntry.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      final status = periodEntry.isEmpty
          ? PaymentStatus.notSubmitted
          : periodEntry.first.status;
      return MemberPaymentStatus(
        memberId: r.id,
        displayName: r.displayName,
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
    for (final e in ledger) {
      if (e.status == PaymentStatus.verified &&
          e.kind == ActivityKind.contribution &&
          !e.occurredAt.isBefore(_periodStart)) {
        verifiedThisPeriodPaisa += e.magnitudePaisa;
      }
    }

    // monthlyTarget: sum of all roster expected amounts.
    final monthlyTargetPaisa = _roster.fold<int>(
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
    final upcomingDeadlines = [
      UpcomingDeadline(
        title: 'November contributions',
        dueDate: DateTime(2026, 11, 5),
        outstandingMemberCount: novOutstanding,
      ),
      UpcomingDeadline(
        title: 'December contributions',
        dueDate: DateTime(2026, 12, 5),
        outstandingMemberCount: _roster.length,
      ),
    ];

    // -----------------------------------------------------------------------
    // 5. balanceHistory: one point per calendar month from earliest entry
    //    through the period month. Pending entries never contribute.
    // -----------------------------------------------------------------------
    final balanceHistory = _buildBalanceHistory(ledger);

    return DashboardSummary(
      groupName: 'Himalayan Crew',
      periodStart: _periodStart,
      dueDate: _dueDate,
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
  /// Scans from the earliest entry month through [_periodStart]'s month,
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
    final endMonth = DateTime(_periodStart.year, _periodStart.month);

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
              month.year == _periodStart.year &&
              month.month == _periodStart.month,
        ),
      );
    }

    return history;
  }
}
