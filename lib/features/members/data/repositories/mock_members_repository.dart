/// Mock data; replaced by an API-backed repository later.
library;

import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../domain/entities/group_member.dart';
import '../../domain/entities/member_detail.dart';
import '../../domain/repositories/members_repository.dart';

/// In-memory mock implementation of [MembersRepository] deriving member metrics
/// and payment histories from shared ledger data.
class MockMembersRepository implements MembersRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// Optional custom ledger entries for testing; falls back to [kMockDefaultEntries].
  final List<MockLedgerEntry>? entries;

  /// Creates a [MockMembersRepository].
  const MockMembersRepository({
    this.latency = const Duration(milliseconds: 400),
    this.entries,
  });

  @override
  Future<List<GroupMember>> getMembers() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final ledger = entries ?? kMockDefaultEntries;

    return kMockRoster.map((r) {
      final periodEntries = ledger
          .where(
            (e) =>
                e.memberId == r.id &&
                e.kind == ActivityKind.contribution &&
                !e.occurredAt.isBefore(kMockPeriodStart),
          )
          .toList();
      periodEntries.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

      final currentStatus = periodEntries.isEmpty
          ? PaymentStatus.notSubmitted
          : periodEntries.first.status;

      return GroupMember(
        id: r.id,
        displayName: r.name,
        roles: r.roles,
        joinedAt: r.joinedAt,
        isCurrentUser: r.isCurrentUser,
        currentPeriodStatus: currentStatus,
      );
    }).toList();
  }

  @override
  Future<MemberDetail?> getMemberDetail(String memberId) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final rosterMatches = kMockRoster.where((r) => r.id == memberId).toList();
    if (rosterMatches.isEmpty) return null;
    final rosterMember = rosterMatches.first;

    final ledger = entries ?? kMockDefaultEntries;

    // 1. Current period status
    final periodEntries = ledger
        .where(
          (e) =>
              e.memberId == memberId &&
              e.kind == ActivityKind.contribution &&
              !e.occurredAt.isBefore(kMockPeriodStart),
        )
        .toList();
    periodEntries.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final currentStatus = periodEntries.isEmpty
        ? PaymentStatus.notSubmitted
        : periodEntries.first.status;

    final groupMember = GroupMember(
      id: rosterMember.id,
      displayName: rosterMember.name,
      roles: rosterMember.roles,
      joinedAt: rosterMember.joinedAt,
      isCurrentUser: rosterMember.isCurrentUser,
      currentPeriodStatus: currentStatus,
    );

    // 2. Earliest entry month determination
    var earliest = kMockPeriodStart;
    if (ledger.isNotEmpty) {
      earliest = ledger.first.occurredAt;
      for (final e in ledger) {
        if (e.occurredAt.isBefore(earliest)) earliest = e.occurredAt;
      }
    }
    final startMonth = DateTime(earliest.year, earliest.month);
    final currentMonth = DateTime(
      kMockPeriodStart.year,
      kMockPeriodStart.month,
    );

    // Build calendar months from startMonth through currentMonth
    final months = <DateTime>[];
    var cursor = startMonth;
    while (!cursor.isAfter(currentMonth)) {
      months.add(cursor);
      final next = cursor.month == 12
          ? DateTime(cursor.year + 1, 1)
          : DateTime(cursor.year, cursor.month + 1);
      cursor = next;
    }

    // 3. Member contribution history (newest month first)
    final memberContributions = ledger
        .where(
          (e) => e.memberId == memberId && e.kind == ActivityKind.contribution,
        )
        .toList();

    final history = <MemberContributionRecord>[];
    for (final month in months.reversed) {
      final nextMonth = month.month == 12
          ? DateTime(month.year + 1, 1)
          : DateTime(month.year, month.month + 1);

      final monthEntries = memberContributions
          .where(
            (e) =>
                !e.occurredAt.isBefore(month) &&
                e.occurredAt.isBefore(nextMonth),
          )
          .toList();
      monthEntries.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

      if (monthEntries.isNotEmpty) {
        final entry = monthEntries.first;
        final isPaidStatus =
            entry.status == PaymentStatus.verified ||
            entry.status == PaymentStatus.pendingVerification;
        final paid = isPaidStatus
            ? Money.paisa(entry.magnitudePaisa)
            : const Money.zero();
        history.add(
          MemberContributionRecord(
            month: month,
            expected: Money.paisa(rosterMember.expectedPaisa),
            paid: paid,
            status: entry.status,
            recordedAt: entry.occurredAt,
          ),
        );
      } else {
        final isCurrent =
            month.year == currentMonth.year &&
            month.month == currentMonth.month;
        history.add(
          MemberContributionRecord(
            month: month,
            expected: Money.paisa(rosterMember.expectedPaisa),
            paid: const Money.zero(),
            status: isCurrent
                ? PaymentStatus.notSubmitted
                : PaymentStatus.overdue,
            recordedAt: null,
          ),
        );
      }
    }

    // 4. Cumulative totals
    var verifiedPaisa = 0;
    var pendingPaisa = 0;
    for (final e in memberContributions) {
      if (e.status == PaymentStatus.verified) {
        verifiedPaisa += e.magnitudePaisa;
      } else if (e.status == PaymentStatus.pendingVerification) {
        pendingPaisa += e.magnitudePaisa;
      }
    }

    final verifiedMonthCount = history
        .where((r) => r.status == PaymentStatus.verified)
        .length;

    return MemberDetail(
      member: groupMember,
      verifiedTotal: Money.paisa(verifiedPaisa),
      pendingTotal: Money.paisa(pendingPaisa),
      verifiedMonthCount: verifiedMonthCount,
      history: history,
    );
  }
}
