import 'mock_ledger_data.dart';

/// Mutable mock-only group store; replaced by the API-backed data source later.
class MockGroupStore {
  /// Creates a store seeded with the default mock group and demo membership.
  MockGroupStore({
    Map<String, MockGroupData>? groups,
    Map<String, String>? membershipByUserId,
  }) : groups = Map<String, MockGroupData>.of(groups ?? kMockGroups),
       membershipByUserId = Map<String, String>.of(
         membershipByUserId ?? const {'u-demo': 'g1'},
       );

  /// Mutable group records keyed by group id.
  final Map<String, MockGroupData> groups;

  /// Membership keyed by authenticated user id.
  final Map<String, String> membershipByUserId;

  int _groupCounter = 0;

  /// Returns a unique mock group identifier.
  String nextGroupId() {
    do {
      _groupCounter++;
    } while (groups.containsKey('g-$_groupCounter'));
    return 'g-$_groupCounter';
  }

  /// Adds [data] and records its owner membership.
  void addGroup(MockGroupData data, {required String ownerUserId}) {
    groups[data.id] = data;
    membershipByUserId[ownerUserId] = data.id;
  }
}
