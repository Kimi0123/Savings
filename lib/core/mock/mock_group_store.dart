import 'mock_ledger_data.dart';

enum MockInvitationStatus { pending, accepted, revoked }

class MockInvitation {
  final String id;
  final String groupId;
  final String code;
  MockInvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;

  MockInvitation({
    required this.id,
    required this.groupId,
    required this.code,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });
}

/// Mutable mock-only group store; replaced by the API-backed data source later.
class MockGroupStore {
  /// Creates a store seeded with the default mock group and demo membership.
  MockGroupStore({
    Map<String, MockGroupData>? groups,
    Map<String, String>? membershipByUserId,
    List<MockInvitation>? invitations,
  }) : groups = Map<String, MockGroupData>.of(groups ?? kMockGroups),
       membershipByUserId = Map<String, String>.of(
         membershipByUserId ?? const {'u-demo': 'g1'},
       ),
       invitations = List<MockInvitation>.of(
         invitations ??
             [
               MockInvitation(
                 id: 'i1',
                 groupId: 'g1',
                 code: 'HIMA2345',
                 status: MockInvitationStatus.pending,
                 createdAt: DateTime(2026, 11, 1),
                 expiresAt: DateTime(2026, 12, 1),
               ),
             ],
       );

  /// Mutable group records keyed by group id.
  final Map<String, MockGroupData> groups;

  /// Membership keyed by authenticated user id.
  final Map<String, String> membershipByUserId;

  final List<MockInvitation> invitations;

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
