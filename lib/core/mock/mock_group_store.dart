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

/// Mock of the server AuditLog for group configuration changes.
class MockAuditEntry {
  final String id, groupId, actorUserId, action, field, before, after;
  final DateTime at;
  const MockAuditEntry({
    required this.id,
    required this.groupId,
    required this.actorUserId,
    required this.action,
    required this.field,
    required this.before,
    required this.after,
    required this.at,
  });
}

/// Mutable mock-only group store; replaced by the API-backed data source later.
class MockGroupStore {
  /// Creates a store seeded with the default mock group and demo membership.
  MockGroupStore({
    Map<String, MockGroupData>? groups,
    Map<String, String>? membershipByUserId,
    List<MockInvitation>? invitations,
    List<MockAuditEntry>? auditLog,
  }) : groups = _copyGroups(groups ?? kMockGroups),
       membershipByUserId = Map<String, String>.of(
         membershipByUserId ?? const {'u-demo': 'g1'},
       ),
       invitations =
           (invitations ??
                   [
                     MockInvitation(
                       id: 'i1',
                       groupId: 'g1',
                       code: 'HIMA2345',
                       status: MockInvitationStatus.pending,
                       createdAt: DateTime(2026, 11, 1),
                       expiresAt: DateTime(2026, 12, 1),
                     ),
                   ])
               .map(_copyInvitation)
               .toList(),
       auditLog = List.of(auditLog ?? const []);

  static Map<String, MockGroupData> _copyGroups(
    Map<String, MockGroupData> source,
  ) => Map<String, MockGroupData>.fromEntries(
    source.entries.map(
      (entry) => MapEntry(
        entry.key,
        MockGroupData(
          id: entry.value.id,
          name: entry.value.name,
          expectedPaisa: entry.value.expectedPaisa,
          dueDay: entry.value.dueDay,
          createdAt: entry.value.createdAt,
          roster: List.of(entry.value.roster),
          entries: List.of(entry.value.entries),
        ),
      ),
    ),
  );

  static MockInvitation _copyInvitation(MockInvitation invitation) =>
      MockInvitation(
        id: invitation.id,
        groupId: invitation.groupId,
        code: invitation.code,
        status: invitation.status,
        createdAt: invitation.createdAt,
        expiresAt: invitation.expiresAt,
      );

  /// Mutable group records keyed by group id.
  final Map<String, MockGroupData> groups;

  /// Membership keyed by authenticated user id.
  final Map<String, String> membershipByUserId;

  final List<MockInvitation> invitations;
  final List<MockAuditEntry> auditLog;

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
