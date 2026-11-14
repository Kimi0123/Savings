import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../core/mock/obligation_status.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/utils/calendar_date_utils.dart';
import '../../domain/entities/contribution_obligation.dart';
import '../../domain/entities/contribution_period.dart';
import '../../domain/repositories/contributions_repository.dart';

/// Mock data; replaced by an API-backed repository later.
class MockContributionsRepository implements ContributionsRepository {
  /// Artificial delay simulated on repository operations.
  final Duration latency;

  /// In-memory group data keyed by group id.
  final Map<String, MockGroupData> groups;

  /// Returns the authenticated viewer's user id.
  final String? Function()? currentUserId;

  /// Creates a [MockContributionsRepository].
  MockContributionsRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
    String? Function()? currentUserId,
  }) : groups = groups ?? kMockGroups,
       currentUserId = currentUserId ?? (() => 'u-demo');

  Future<void> _delay() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  MockGroupData _requireGroup(String groupId) {
    final group = groups[groupId];
    if (group == null) throw const GroupAccessException();
    return group;
  }

  DateTime _earliestPeriodStart(MockGroupData group) {
    var earliest = monthStart(group.createdAt);
    final anchor = monthStart(kMockPeriodStart);
    if (anchor.isBefore(earliest)) earliest = anchor;
    for (final entry in group.entries) {
      final entryMonth = entry.kind == ActivityKind.contribution
          ? entry.effectivePeriodMonth
          : monthStart(entry.occurredAt);
      if (entryMonth.isBefore(earliest)) earliest = entryMonth;
    }
    return earliest;
  }

  List<DateTime> _periodMonths(MockGroupData group) {
    final first = _earliestPeriodStart(group);
    final anchor = monthStart(kMockPeriodStart);
    final months = <DateTime>[];
    var month = first;
    while (!month.isAfter(anchor)) {
      months.add(month);
      month = nextMonthStart(month);
    }
    return months;
  }

  String _periodId(DateTime month) =>
      '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}';

  MockLedgerEntry? _latestContribution(
    MockGroupData group,
    String memberId,
    DateTime month,
  ) {
    final nextMonth = nextMonthStart(month);
    final entries =
        group.entries
            .where(
              (entry) =>
                  entry.memberId == memberId &&
                  entry.kind == ActivityKind.contribution &&
                  !entry.effectivePeriodMonth.isBefore(month) &&
                  entry.effectivePeriodMonth.isBefore(nextMonth),
            )
            .toList()
          ..sort((first, second) {
            return second.occurredAt.compareTo(first.occurredAt);
          });
    return entries.firstOrNull;
  }

  List<ContributionObligation> _obligations(
    MockGroupData group,
    DateTime month,
  ) {
    final periodEnd = nextMonthStart(month);
    final viewerId = currentUserId?.call();
    return group.roster
        .where(
          (member) =>
              member.joinedAt.isBefore(periodEnd) &&
              (member.leftAt == null || !member.leftAt!.isBefore(periodEnd)),
        )
        .map((member) {
          final status = deriveObligationStatus(
            entries: group.entries,
            memberId: member.id,
            periodStart: month,
            anchorPeriodStart: kMockPeriodStart,
          );
          final latest = _latestContribution(group, member.id, month);
          final hasPaidAmount =
              status == PaymentStatus.verified ||
              status == PaymentStatus.pendingVerification;
          return ContributionObligation(
            memberId: member.id,
            memberName: member.name,
            isCurrentUser: member.userId != null && member.userId == viewerId,
            expected: Money.paisa(group.expectedPaisa),
            paid: hasPaidAmount && latest != null
                ? Money.paisa(latest.magnitudePaisa)
                : const Money.zero(),
            status: status,
            recordedAt: latest?.occurredAt,
          );
        })
        .toList();
  }

  ContributionPeriodDetail _buildDetail(MockGroupData group, DateTime month) {
    final obligations = _obligations(group, month);
    final expectedTotal = Money.paisa(group.expectedPaisa * obligations.length);
    var verifiedPaisa = 0;
    var pendingPaisa = 0;
    for (final entry in group.entries) {
      if (entry.kind != ActivityKind.contribution ||
          entry.effectivePeriodMonth.isBefore(month) ||
          !entry.effectivePeriodMonth.isBefore(nextMonthStart(month))) {
        continue;
      }
      if (entry.status == PaymentStatus.verified) {
        verifiedPaisa += entry.magnitudePaisa;
      } else if (entry.status == PaymentStatus.pendingVerification) {
        pendingPaisa += entry.magnitudePaisa;
      }
    }

    final summary = ContributionPeriodSummary(
      id: _periodId(month),
      month: month,
      dueDate: dueDateFor(month.year, month.month, group.dueDay),
      expectedTotal: expectedTotal,
      verifiedReceived: Money.paisa(verifiedPaisa),
      pendingTotal: Money.paisa(pendingPaisa),
      obligatedCount: obligations.length,
      verifiedObligationCount: obligations
          .where((obligation) => obligation.status == PaymentStatus.verified)
          .length,
      isCurrent: monthStart(kMockPeriodStart) == month,
      aggregateStatus: _aggregateStatus(obligations),
    );
    return ContributionPeriodDetail(
      summary: summary,
      obligations: List.unmodifiable(obligations),
    );
  }

  PaymentStatus _aggregateStatus(List<ContributionObligation> obligations) {
    if (obligations.isEmpty) return PaymentStatus.notSubmitted;
    if (obligations.every(
      (obligation) => obligation.status == PaymentStatus.verified,
    )) {
      return PaymentStatus.verified;
    }
    if (obligations.any(
      (obligation) => obligation.status == PaymentStatus.overdue,
    )) {
      return PaymentStatus.overdue;
    }
    if (obligations.any(
      (obligation) => obligation.status == PaymentStatus.pendingVerification,
    )) {
      return PaymentStatus.pendingVerification;
    }
    if (obligations.any(
      (obligation) => obligation.status == PaymentStatus.rejected,
    )) {
      return PaymentStatus.rejected;
    }
    return PaymentStatus.notSubmitted;
  }

  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async {
    await _delay();
    final group = _requireGroup(groupId);
    return _periodMonths(
      group,
    ).reversed.map((month) => _buildDetail(group, month).summary).toList();
  }

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async {
    await _delay();
    final group = _requireGroup(groupId);
    if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(periodId)) {
      return null;
    }
    final year = int.parse(periodId.substring(0, 4));
    final monthNumber = int.parse(periodId.substring(5, 7));
    final month = DateTime(year, monthNumber);
    if (month.year != year ||
        month.month != monthNumber ||
        !_periodMonths(group).contains(month)) {
      return null;
    }
    return _buildDetail(group, month);
  }
}
