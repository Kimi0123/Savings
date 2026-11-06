/// Mock data; replaced by an API-backed repository later.
library;

import 'package:intl/intl.dart';

import '../../../../core/error/group_access_exception.dart';
import '../../../../core/mock/mock_ledger_data.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/utils/day_ordinal.dart';
import '../../domain/entities/update_item.dart';
import '../../domain/repositories/updates_repository.dart';

/// In-memory mock implementation of [UpdatesRepository] deriving update items
/// from the canonical mock ledger and roster data.
class MockUpdatesRepository implements UpdatesRepository {
  /// Simulated latency before completing queries.
  final Duration latency;

  /// In-memory group data map.
  final Map<String, MockGroupData> groups;

  /// Optional custom update items for testing; falls back to default updates.
  final List<UpdateItem>? updates;

  /// Creates a [MockUpdatesRepository].
  MockUpdatesRepository({
    this.latency = const Duration(milliseconds: 400),
    Map<String, MockGroupData>? groups,
    this.updates,
  }) : groups = groups ?? kMockGroups;

  /// Builds the default update items derived from [groupData].
  static List<UpdateItem> _buildDefaultUpdates(MockGroupData groupData) {
    final items = <UpdateItem>[];

    // 1. Pending contribution (u1)
    final pendingEntries = groupData.entries
        .where(
          (e) =>
              e.status == PaymentStatus.pendingVerification &&
              e.kind == ActivityKind.contribution,
        )
        .toList();
    if (pendingEntries.isNotEmpty) {
      final pendingEntry = pendingEntries.first;
      final rosterMatches = groupData.roster
          .where((m) => m.id == pendingEntry.memberId)
          .toList();
      final memberName = rosterMatches.isNotEmpty
          ? rosterMatches.first.name
          : 'A member';
      final pendingMonth = DateFormat('MMMM').format(pendingEntry.occurredAt);
      items.add(
        UpdateItem(
          id: 'u1',
          kind: UpdateKind.paymentVerification,
          title: 'Payment awaiting verification',
          body:
              "$memberName's $pendingMonth contribution is pending. It is not "
              'included in the verified balance.',
          createdAt: pendingEntry.occurredAt,
          isRead: false,
        ),
      );
    }

    // 2. Due date reminder (u2)
    final dueDate = DateTime(2026, 11, groupData.dueDay);
    final dueDayMonth = DateFormat('d MMM').format(dueDate);
    final dueMonthLong = DateFormat('MMMM').format(dueDate);
    items.add(
      UpdateItem(
        id: 'u2',
        kind: UpdateKind.reminder,
        title: 'Contributions due $dueDayMonth',
        body: '$dueMonthLong contributions are due on $dueDayMonth.',
        createdAt: DateTime(2026, 11, 3),
        isRead: false,
      ),
    );

    // 3. Expense update (u3)
    final expenseEntries = groupData.entries
        .where((e) => e.kind == ActivityKind.expense)
        .toList();
    if (expenseEntries.isNotEmpty) {
      final expenseEntry = expenseEntries.first;
      final expenseAmount = Money.paisa(expenseEntry.magnitudePaisa).formatted;
      items.add(
        UpdateItem(
          id: 'u3',
          kind: UpdateKind.announcement,
          title: 'Group dinner recorded',
          body:
              'A $expenseAmount expense for the monthly group dinner was recorded.',
          createdAt: expenseEntry.occurredAt,
          isRead: true,
        ),
      );
    }

    // 4. Interest update (u4)
    final interestEntries = groupData.entries
        .where((e) => e.kind == ActivityKind.interest)
        .toList();
    if (interestEntries.isNotEmpty) {
      final interestEntry = interestEntries.first;
      final interestAmount = Money.paisa(
        interestEntry.magnitudePaisa,
      ).formatted;
      items.add(
        UpdateItem(
          id: 'u4',
          kind: UpdateKind.announcement,
          title: 'Interest credited',
          body:
              '$interestAmount bank interest was added to the verified balance.',
          createdAt: interestEntry.occurredAt,
          isRead: true,
        ),
      );
    }

    // 5. Welcome update (u5) is available after the group has activity.
    if (groupData.entries.isNotEmpty) {
      final monthlyContribution = Money.paisa(
        groupData.expectedPaisa,
      ).formatted;
      items.add(
        UpdateItem(
          id: 'u5',
          kind: UpdateKind.announcement,
          title: 'Welcome to ${groupData.name}',
          body:
              'Monthly contribution is $monthlyContribution, due on the ${formatDayOrdinal(groupData.dueDay)} of each month.',
          createdAt: groupData.createdAt,
          isRead: true,
        ),
      );
    }

    return items;
  }

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final groupData = groups[groupId];
    if (groupData == null) {
      throw const GroupAccessException();
    }

    final items = updates ?? _buildDefaultUpdates(groupData);
    // Sort newest first; tie-break by id descending.
    final sorted = [...items];
    sorted.sort((a, b) {
      final cmp = b.createdAt.compareTo(a.createdAt);
      if (cmp != 0) return cmp;
      return b.id.compareTo(a.id);
    });
    return sorted;
  }
}
