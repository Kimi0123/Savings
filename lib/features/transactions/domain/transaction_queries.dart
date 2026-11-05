import 'entities/activity_filter.dart';
import 'entities/transaction_record.dart';

/// Group of transaction records belonging to the same calendar month.
class TransactionMonthGroup {
  /// The calendar month representing this group (normalized to the 1st of the month).
  final DateTime month;

  /// Transactions belonging to this month, ordered newest first.
  final List<TransactionRecord> items;

  /// Creates a const [TransactionMonthGroup].
  const TransactionMonthGroup({required this.month, required this.items});
}

/// Filters [items] according to the given [filter], preserving original list order.
List<TransactionRecord> applyActivityFilter(
  List<TransactionRecord> items,
  ActivityFilter filter,
) {
  if (!filter.isActive) return List.unmodifiable(items);

  return items.where((item) {
    if (filter.kind != null && item.kind != filter.kind) {
      return false;
    }
    if (filter.status != null && item.status != filter.status) {
      return false;
    }
    return true;
  }).toList();
}

/// Groups [items] by calendar month, returning groups sorted newest month first,
/// with items within each month sorted newest first.
List<TransactionMonthGroup> groupByMonth(List<TransactionRecord> items) {
  if (items.isEmpty) return const [];

  final map = <DateTime, List<TransactionRecord>>{};
  for (final item in items) {
    final monthKey = DateTime(item.occurredAt.year, item.occurredAt.month);
    map.putIfAbsent(monthKey, () => []).add(item);
  }

  final sortedMonths = map.keys.toList()..sort((a, b) => b.compareTo(a));

  return sortedMonths.map((m) {
    final monthItems = List<TransactionRecord>.from(map[m]!)
      ..sort((a, b) {
        final cmp = b.occurredAt.compareTo(a.occurredAt);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });
    return TransactionMonthGroup(
      month: m,
      items: List.unmodifiable(monthItems),
    );
  }).toList();
}
