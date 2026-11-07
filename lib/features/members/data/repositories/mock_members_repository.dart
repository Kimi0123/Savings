/// Mock data; replaced by an API-backed repository later.
library;

import '../../../../core/error/group_access_exception.dart';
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

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;
  final String? Function()? currentUserId;

  /// Creates a [MockMembersRepository].
  MockMembersRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
    String? Function()? currentUserId,
  }) : groups = groups ?? kMockGroups,
       currentUserId = currentUserId ?? (() => 'u-demo');

  static PaymentStatus _deriveCurrentPeriodStatus(
    List<MockLedgerEntry> ledger,
    String memberId,
  ) {
    final periodEntries = ledger
        .where(
          (e) =>
              e.memberId == memberId &&
              e.kind == ActivityKind.contribution &&
              !e.occurredAt.isBefore(kMockPeriodStart),
        )
        .toList();
    periodEntries.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    return periodEntries.isEmpty
        ? PaymentStatus.notSubmitted
        : periodEntries.first.status;
  }

  static DateTime _nextMonth(DateTime date) {
    return date.month == 12
        ? DateTime(date.year + 1, 1)
        : DateTime(date.year, date.month + 1);
  }

  @override
  Future<List<GroupMember>> getMembers({required String groupId}) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final ledger = groupData.entries;

    return groupData.roster.map((r) {
      final currentStatus = _deriveCurrentPeriodStatus(ledger, r.id);

      return GroupMember(
        id: r.id,
        displayName: r.name,
        roles: r.roles,
        joinedAt: r.joinedAt,
        isCurrentUser: r.userId != null && r.userId == currentUserId?.call(),
        currentPeriodStatus: currentStatus,
      );
    }).toList();
  }

  @override
  Future<MemberDetail?> getMemberDetail({
    required String groupId,
    required String memberId,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final rosterMatches = groupData.roster
        .where((r) => r.id == memberId)
        .toList();
    if (rosterMatches.isEmpty) return null;
    final rosterMember = rosterMatches.first;

    final ledger = groupData.entries;

    // 1. Current period status
    final currentStatus = _deriveCurrentPeriodStatus(ledger, memberId);

    final groupMember = GroupMember(
      id: rosterMember.id,
      displayName: rosterMember.name,
      roles: rosterMember.roles,
      joinedAt: rosterMember.joinedAt,
      isCurrentUser:
          rosterMember.userId != null &&
          rosterMember.userId == currentUserId?.call(),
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
      cursor = _nextMonth(cursor);
    }

    // 3. Member contribution history (newest month first)
    final memberContributions = ledger
        .where(
          (e) => e.memberId == memberId && e.kind == ActivityKind.contribution,
        )
        .toList();

    final history = <MemberContributionRecord>[];
    for (final month in months.reversed) {
      final nextMonth = _nextMonth(month);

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
