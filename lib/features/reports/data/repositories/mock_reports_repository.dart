import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/report_range_exception.dart';
import '../../../../core/mock/ledger_math.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/ledger_line.dart';
import '../../domain/member_line.dart';
import '../../domain/report_builders.dart';
import '../../domain/report_entities.dart';
import '../../domain/repositories/reports_repository.dart';

/// Mock data; replaced by an API-backed repository later.
class MockReportsRepository implements ReportsRepository {
  final Duration latency;
  final MockGroupStore store;
  final AuthUser? Function()? currentUser;
  final DateTime Function() _now;

  factory MockReportsRepository({
    Duration latency = const Duration(milliseconds: 400),
    MockGroupStore? store,
    Map<String, MockGroupData>? groups,
    AuthUser? Function()? currentUser,
    DateTime Function()? now,
  }) {
    if (store == null && groups != null) {
      throw ArgumentError(
        'Pass store: (a MockGroupStore) instead of groups: so repositories share '
        'one data set; a groups map would be copied.',
      );
    }
    final resolvedStore = store ?? MockGroupStore();
    if (store != null &&
        groups != null &&
        !identical(groups, resolvedStore.groups)) {
      throw ArgumentError('groups must be the same map as store.groups');
    }
    return MockReportsRepository._(
      latency: latency,
      store: resolvedStore,
      currentUser: currentUser,
      now: now ?? DateTime.now,
    );
  }

  MockReportsRepository._({
    required this.latency,
    required this.store,
    required this.currentUser,
    required this._now,
  });

  Future<void> _delay() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
  }

  MockGroupData _authorizedGroup(String groupId) {
    final group = store.groups[groupId];
    final userId = currentUser?.call()?.id;
    if (group == null ||
        userId == null ||
        !group.activeRoster.any((member) => member.userId == userId)) {
      throw const GroupAccessException();
    }
    return group;
  }

  void _checkMonth(MockGroupData group, DateTime month) {
    final normalized = DateTime(month.year, month.month);
    final created = DateTime(group.createdAt.year, group.createdAt.month);
    final now = DateTime(_now().year, _now().month);
    if (normalized.isBefore(created) || normalized.isAfter(now)) {
      throw const ReportRangeException();
    }
  }

  List<LedgerLine> _lines(MockGroupData group) => group.entries
      .map(
        (entry) => LedgerLine(
          id: entry.id,
          kind: entry.kind,
          status: entry.status,
          amount: Money.paisa(entry.magnitudePaisa),
          signed: Money.paisa(signedPaisa(entry)),
          occurredAt: entry.occurredAt,
          periodMonth: entry.effectivePeriodMonth,
          memberId: entry.memberId,
          title: entry.title,
          reversesId: entry.reversesEntryId,
        ),
      )
      .toList(growable: false);

  List<ReportMember> _members(MockGroupData group) => group.roster
      .map(
        (member) => ReportMember(
          id: member.id,
          name: member.name,
          joinedAt: member.joinedAt,
          leftAt: member.leftAt,
        ),
      )
      .toList(growable: false);

  @override
  Future<MonthlyReport> getMonthlyReport({
    required String groupId,
    required DateTime month,
  }) async {
    await _delay();
    final group = _authorizedGroup(groupId);
    _checkMonth(group, month);
    return buildMonthlyReport(
      lines: _lines(group),
      members: _members(group),
      expectedPerMember: Money.paisa(group.expectedPaisa),
      month: month,
      anchorMonth: group.createdAt,
    );
  }

  @override
  Future<MemberReport> getMemberReport({
    required String groupId,
    required DateTime month,
  }) async {
    await _delay();
    final group = _authorizedGroup(groupId);
    _checkMonth(group, month);
    return buildMemberReport(
      lines: _lines(group),
      members: _members(group),
      expectedPerMember: Money.paisa(group.expectedPaisa),
      month: month,
      anchorMonth: group.createdAt,
    );
  }

  @override
  Future<AnnualReport> getAnnualReport({
    required String groupId,
    required int year,
    required DateTime lastMonth,
  }) async {
    await _delay();
    final group = _authorizedGroup(groupId);
    final now = _now();
    if (year < group.createdAt.year ||
        year > now.year ||
        lastMonth.year != year ||
        lastMonth.isAfter(DateTime(now.year, now.month))) {
      throw const ReportRangeException();
    }
    return buildAnnualReport(
      lines: _lines(group),
      year: year,
      lastMonth: lastMonth,
    );
  }

  @override
  Future<OutflowReport> getOutflowReport({
    required String groupId,
    required int year,
    required ActivityKind kind,
  }) async {
    await _delay();
    final group = _authorizedGroup(groupId);
    final now = _now();
    if (year < group.createdAt.year || year > now.year) {
      throw const ReportRangeException();
    }
    if (!kind.isOutflow) throw const ReportRangeException();
    return buildOutflowReport(lines: _lines(group), year: year, kind: kind);
  }
}
