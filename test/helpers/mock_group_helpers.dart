import 'package:broke_travelers/core/mock/mock_ledger_data.dart';

/// Test helper providing custom entries/roster for a group while keeping defaults.
Map<String, MockGroupData> groupsWith({
  String id = 'g1',
  String? name,
  int? expectedPaisa,
  int? dueDay,
  DateTime? createdAt,
  List<MockRosterMember>? roster,
  List<MockLedgerEntry>? entries,
}) {
  final base = kMockGroups[id];
  return {
    ...kMockGroups,
    id: MockGroupData(
      id: id,
      name: name ?? base?.name ?? 'Test Group',
      expectedPaisa: expectedPaisa ?? base?.expectedPaisa ?? 700 * 100,
      dueDay: dueDay ?? base?.dueDay ?? 5,
      createdAt: createdAt ?? base?.createdAt ?? DateTime(2026, 9, 1),
      roster: roster ?? base?.roster ?? kMockRoster,
      entries: entries ?? base?.entries ?? kMockDefaultEntries,
    ),
  };
}
