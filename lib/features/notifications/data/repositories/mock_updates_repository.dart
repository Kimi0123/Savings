/// Mock data; replaced by an API-backed repository later.
library;

import 'package:intl/intl.dart';

import '../../../../core/mock/mock_ledger_data.dart';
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

  /// Optional custom update items for testing; falls back to [_buildDefaultUpdates].
  final List<UpdateItem>? updates;

  /// Creates a [MockUpdatesRepository].
  const MockUpdatesRepository({
    this.latency = const Duration(milliseconds: 400),
    this.updates,
  });

  /// Builds the default update items derived from [kMockDefaultEntries] and [kMockRoster].
  static List<UpdateItem> _buildDefaultUpdates() {
    // Derive pending member data from the first pendingVerification entry.
    final pendingEntry = kMockDefaultEntries.firstWhere(
      (e) => e.status == PaymentStatus.pendingVerification,
    );
    final pendingMember = kMockRoster.firstWhere(
      (m) => m.id == pendingEntry.memberId,
    );
    final pendingMonth = DateFormat('MMMM').format(pendingEntry.occurredAt);

    // Derive expense entry (e10 — group dinner).
    final expenseEntry = kMockDefaultEntries.firstWhere((e) => e.id == 'e10');
    final expenseAmount = Money.paisa(expenseEntry.magnitudePaisa).formatted;

    // Derive interest entry (e09 — bank interest).
    final interestEntry = kMockDefaultEntries.firstWhere((e) => e.id == 'e09');
    final interestAmount = Money.paisa(interestEntry.magnitudePaisa).formatted;

    // Derive monthly contribution from current user and due date from kMockDueDate.
    final currentUser = kMockRoster.firstWhere((m) => m.isCurrentUser);
    final monthlyContribution = Money.paisa(
      currentUser.expectedPaisa,
    ).formatted;
    final dueDay = kMockDueDate.day;
    final dueDayMonth = DateFormat('d MMM').format(kMockDueDate);
    final dueMonthLong = DateFormat('MMMM').format(kMockDueDate);

    return [
      UpdateItem(
        id: 'u1',
        kind: UpdateKind.paymentVerification,
        title: 'Payment awaiting verification',
        body:
            "${pendingMember.name}'s $pendingMonth contribution is pending. It is not "
            'included in the verified balance.',
        createdAt: DateTime(2026, 11, 4),
        isRead: false,
      ),
      UpdateItem(
        id: 'u2',
        kind: UpdateKind.reminder,
        title: 'Contributions due $dueDayMonth',
        body: '$dueMonthLong contributions are due on $dueDayMonth.',
        createdAt: DateTime(2026, 11, 3),
        isRead: false,
      ),
      UpdateItem(
        id: 'u3',
        kind: UpdateKind.announcement,
        title: 'Group dinner recorded',
        body:
            'A $expenseAmount expense for the monthly group dinner was recorded.',
        createdAt: DateTime(2026, 10, 30),
        isRead: true,
      ),
      UpdateItem(
        id: 'u4',
        kind: UpdateKind.announcement,
        title: 'Interest credited',
        body:
            '$interestAmount bank interest was added to the verified balance.',
        createdAt: DateTime(2026, 10, 28),
        isRead: true,
      ),
      UpdateItem(
        id: 'u5',
        kind: UpdateKind.announcement,
        title: 'Welcome to Himalayan Crew',
        body:
            'Monthly contribution is $monthlyContribution, due on the ${formatDayOrdinal(dueDay)} of each month.',
        createdAt: DateTime(2026, 9, 1),
        isRead: true,
      ),
    ];
  }

  @override
  Future<List<UpdateItem>> getUpdates() async {
    await Future<void>.delayed(latency);
    final items = updates ?? _buildDefaultUpdates();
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
