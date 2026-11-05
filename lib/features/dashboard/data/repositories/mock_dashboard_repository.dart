import '../../domain/entities/activity_item.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/entities/upcoming_deadline.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

// ---------------------------------------------------------------------------
// Private record type for a raw ledger entry.
// ---------------------------------------------------------------------------
class _Entry {
  final String id;
  final ActivityKind kind;
  final String title;
  final DateTime occurredAt;
  final int magnitudePaisa; // always positive
  final PaymentStatus status;

  const _Entry({
    required this.id,
    required this.kind,
    required this.title,
    required this.occurredAt,
    required this.magnitudePaisa,
    required this.status,
  });
}

/// Mock data; replaced by an API-backed repository later.
class MockDashboardRepository implements DashboardRepository {
  /// Artificial delay simulating network latency.
  final Duration latency;

  /// Optional member status list for testing varied distribution scenarios.
  final List<MemberPaymentStatus>? members;

  /// Creates a [MockDashboardRepository] with configurable [latency] and optional [members].
  const MockDashboardRepository({
    this.latency = const Duration(milliseconds: 400),
    this.members,
  });

  // -------------------------------------------------------------------------
  // Static entry list — single source of truth for all derived values.
  // -------------------------------------------------------------------------
  static final List<_Entry> _entries = [
    // September 2026 — 4 contributions, all verified
    _Entry(
      id: 'e01',
      kind: ActivityKind.contribution,
      title: "Nirvan's contribution",
      occurredAt: DateTime(2026, 9, 1),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e02',
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 9, 2),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e03',
      kind: ActivityKind.contribution,
      title: "Ram's contribution",
      occurredAt: DateTime(2026, 9, 3),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e04',
      kind: ActivityKind.contribution,
      title: "Hari's contribution",
      occurredAt: DateTime(2026, 9, 4),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    // October 2026 — 4 contributions, verified
    _Entry(
      id: 'e05',
      kind: ActivityKind.contribution,
      title: "Nirvan's contribution",
      occurredAt: DateTime(2026, 10, 1),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e06',
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 10, 2),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e07',
      kind: ActivityKind.contribution,
      title: "Ram's contribution",
      occurredAt: DateTime(2026, 10, 3),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e08',
      kind: ActivityKind.contribution,
      title: "Hari's contribution",
      occurredAt: DateTime(2026, 10, 4),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    // October 2026 — bank interest, verified
    _Entry(
      id: 'e09',
      kind: ActivityKind.interest,
      title: 'Bank interest',
      occurredAt: DateTime(2026, 10, 28),
      magnitudePaisa: 100 * 100,
      status: PaymentStatus.verified,
    ),
    // October 2026 — group expense, verified
    _Entry(
      id: 'e10',
      kind: ActivityKind.expense,
      title: 'Group dinner',
      occurredAt: DateTime(2026, 10, 30),
      magnitudePaisa: 500 * 100,
      status: PaymentStatus.verified,
    ),
    // November 2026 — 3 verified, 1 pending
    _Entry(
      id: 'e11',
      kind: ActivityKind.contribution,
      title: "Nirvan's contribution",
      occurredAt: DateTime(2026, 11, 1),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e12',
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 11, 2),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e13',
      kind: ActivityKind.contribution,
      title: "Ram's contribution",
      occurredAt: DateTime(2026, 11, 3),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.verified,
    ),
    _Entry(
      id: 'e14',
      kind: ActivityKind.contribution,
      title: "Hari's contribution",
      occurredAt: DateTime(2026, 11, 4),
      magnitudePaisa: 700 * 100,
      status: PaymentStatus.pendingVerification,
    ),
  ];

  static const List<MemberPaymentStatus> _mockMembers = [
    MemberPaymentStatus(
      memberId: 'm1',
      displayName: 'Nirvan (you)',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.verified,
    ),
    MemberPaymentStatus(
      memberId: 'm2',
      displayName: 'Sita',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.verified,
    ),
    MemberPaymentStatus(
      memberId: 'm3',
      displayName: 'Ram',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.verified,
    ),
    MemberPaymentStatus(
      memberId: 'm4',
      displayName: 'Hari',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.pendingVerification,
    ),
  ];

  @override
  Future<DashboardSummary> getDashboardSummary() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final activeMembers = members ?? _mockMembers;

    // --- Derive period ---
    final periodStart = DateTime(2026, 11, 1);
    final dueDate = DateTime(2026, 11, 5);

    // --- verifiedThisPeriod: verified contribution inflows in the active period ---
    // If members override is provided, derive from that (supports all-pending test).
    final int verifiedThisPeriodPaisa;
    if (members != null) {
      verifiedThisPeriodPaisa = activeMembers
          .where((m) => m.status == PaymentStatus.verified)
          .fold<int>(0, (acc, m) => acc + m.expectedAmount.paisa);
    } else {
      verifiedThisPeriodPaisa = _entries
          .where(
            (e) =>
                e.status == PaymentStatus.verified &&
                e.kind == ActivityKind.contribution &&
                !e.occurredAt.isBefore(periodStart),
          )
          .fold<int>(0, (acc, e) => acc + e.magnitudePaisa);
    }

    // --- verifiedBalance: signed sum of verified entries only (inflows +, outflows -) ---
    final int totalVerifiedPaisa;
    if (members != null) {
      final prePeriodVerifiedPaisa = _entries
          .where(
            (e) =>
                e.status == PaymentStatus.verified &&
                e.occurredAt.isBefore(periodStart),
          )
          .fold<int>(
            0,
            (acc, e) => e.kind.isOutflow
                ? acc - e.magnitudePaisa
                : acc + e.magnitudePaisa,
          );
      totalVerifiedPaisa = prePeriodVerifiedPaisa + verifiedThisPeriodPaisa;
    } else {
      var sum = 0;
      for (final e in _entries) {
        if (e.status != PaymentStatus.verified) continue;
        if (e.kind.isOutflow) {
          sum -= e.magnitudePaisa;
        } else {
          sum += e.magnitudePaisa;
        }
      }
      totalVerifiedPaisa = sum;
    }

    // --- pendingAmount: sum of pending inflow magnitudes (never affects balance) ---
    final int pendingPaisa;
    if (members != null) {
      pendingPaisa = activeMembers
          .where((m) => m.status == PaymentStatus.pendingVerification)
          .fold<int>(0, (acc, m) => acc + m.expectedAmount.paisa);
    } else {
      var sum = 0;
      for (final e in _entries) {
        if (e.status == PaymentStatus.pendingVerification &&
            !e.kind.isOutflow) {
          sum += e.magnitudePaisa;
        }
      }
      pendingPaisa = sum;
    }

    // --- monthlyTarget: sum of member expected amounts ---
    final monthlyTargetPaisa = activeMembers.fold<int>(
      0,
      (acc, m) => acc + m.expectedAmount.paisa,
    );

    // --- recentActivity: newest 5 entries by occurredAt descending ---
    final sorted = [..._entries]
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final recentActivity = sorted.take(5).map((e) {
      return ActivityItem(
        id: e.id,
        kind: e.kind,
        title: e.title,
        occurredAt: e.occurredAt,
        amount: Money.paisa(e.magnitudePaisa),
        status: e.status,
      );
    }).toList();

    // --- upcomingDeadlines ---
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
        outstandingMemberCount: 4,
      ),
    ];

    return DashboardSummary(
      groupName: 'Himalayan Crew',
      periodStart: periodStart,
      dueDate: dueDate,
      verifiedBalance: Money.paisa(totalVerifiedPaisa),
      pendingAmount: Money.paisa(pendingPaisa),
      monthlyTarget: Money.paisa(monthlyTargetPaisa),
      verifiedThisPeriod: Money.paisa(verifiedThisPeriodPaisa),
      members: activeMembers,
      recentActivity: recentActivity,
      upcomingDeadlines: upcomingDeadlines,
    );
  }
}
