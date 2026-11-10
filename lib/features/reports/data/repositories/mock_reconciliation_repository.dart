import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/mock/ledger_math.dart';
import '../../../../core/mock/mock_group_store.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_user.dart';
import '../../domain/reconciliation.dart';
import '../../domain/repositories/reconciliation_repository.dart';

class MockReconciliationRepository implements ReconciliationRepository {
  final Duration latency;
  final MockGroupStore store;
  final AuthUser? Function()? currentUser;
  final DateTime Function() _now;

  factory MockReconciliationRepository({
    Duration latency = const Duration(milliseconds: 400),
    required MockGroupStore store,
    AuthUser? Function()? currentUser,
    DateTime Function()? now,
  }) => MockReconciliationRepository._(
    latency: latency,
    store: store,
    currentUser: currentUser,
    now: now ?? DateTime.now,
  );

  MockReconciliationRepository._({
    required this.latency,
    required this.store,
    required this.currentUser,
    required this._now,
  });

  Future<void> _delay() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
  }

  ({MockGroupData group, AuthUser user}) _authorized(String groupId) {
    final user = currentUser?.call();
    final group = store.groups[groupId];
    if (user == null ||
        group == null ||
        !group.activeRoster.any((member) => member.userId == user.id)) {
      throw const GroupAccessException();
    }
    return (group: group, user: user);
  }

  int _balance(MockGroupData group, DateTime date) => group.entries
      .where(
        (entry) =>
            entry.status == PaymentStatus.verified &&
            !entry.occurredAt.isAfter(
              DateTime(date.year, date.month, date.day, 23, 59, 59, 999),
            ),
      )
      .fold(0, (total, entry) => total + signedPaisa(entry));

  Reconciliation _toEntity(MockReconciliation value, MockGroupData group) {
    final member = group.roster
        .where((candidate) => candidate.userId == value.recordedByUserId)
        .firstOrNull;
    final name = member?.name ?? 'Member';
    return Reconciliation(
      id: value.id,
      statementDate: value.statementDate,
      bankBalance: Money.paisa(value.bankBalancePaisa),
      recordedBalance: Money.paisa(value.recordedBalancePaisa),
      difference: Money.paisa(value.differencePaisa),
      note: value.note,
      recordedByName: name,
      recordedAt: value.recordedAt,
    );
  }

  @override
  Future<List<Reconciliation>> getReconciliations({
    required String groupId,
  }) async {
    await _delay();
    final access = _authorized(groupId);
    return [
      for (final value
          in store.reconciliations
              .where((item) => item.groupId == groupId)
              .toList()
              .reversed)
        _toEntity(value, access.group),
    ];
  }

  @override
  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  }) async {
    await _delay();
    return Money.paisa(_balance(_authorized(groupId).group, date));
  }

  @override
  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
  }) async {
    await _delay();
    final access = _authorized(groupId);
    final viewer = access.group.activeRoster.firstWhere(
      (member) => member.userId == access.user.id,
    );
    if (!viewer.roles.contains(GroupRole.treasurer)) {
      throw const PermissionDeniedException();
    }
    final dateOnly = DateTime(
      statementDate.year,
      statementDate.month,
      statementDate.day,
    );
    if (dateOnly.isAfter(DateTime(_now().year, _now().month, _now().day)) ||
        bankBalance.isNegative ||
        (note?.length ?? 0) > 200) {
      throw const ReconciliationException(ReconciliationErrorCode.invalidInput);
    }
    if (store.reconciliations.any(
      (item) =>
          item.groupId == groupId &&
          item.statementDate.year == dateOnly.year &&
          item.statementDate.month == dateOnly.month &&
          item.statementDate.day == dateOnly.day,
    )) {
      throw const ReconciliationException(
        ReconciliationErrorCode.alreadyRecorded,
      );
    }
    final recorded = _balance(access.group, dateOnly);
    final value = MockReconciliation(
      id: 'reconciliation-${store.reconciliations.length + 1}',
      groupId: groupId,
      statementDate: dateOnly,
      bankBalancePaisa: bankBalance.paisa,
      recordedBalancePaisa: recorded,
      differencePaisa: bankBalance.paisa - recorded,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      recordedByUserId: access.user.id,
      recordedAt: _now(),
    );
    store.reconciliations.add(value);
    return _toEntity(value, access.group);
  }
}
