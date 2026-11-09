/// Mock data shared by mock repositories; deleted when the API-backed repositories land.
library;

import '../../shared/enums/activity_kind.dart';
import '../../shared/enums/group_role.dart';
import '../../shared/enums/payment_method.dart';
import '../../shared/enums/payment_status.dart';
import 'month_math.dart';

/// A single raw ledger entry in the mock data store.
///
/// [magnitudePaisa] is always positive; sign is determined by [ActivityKind.isOutflow].
/// [memberId] links contribution entries to a member in the roster.
class MockLedgerEntry {
  /// Unique identifier for this entry.
  final String id;

  /// Category of financial activity.
  final ActivityKind kind;

  /// Human-readable description.
  final String title;

  /// Calendar date and time when this activity occurred.
  final DateTime occurredAt;

  /// Magnitude of the transaction in paisa — always positive.
  final int magnitudePaisa;

  /// Verification status of this entry.
  final PaymentStatus status;

  /// Member id linking this entry to a roster member (null for non-contributions).
  final String? memberId;

  /// Payment channel used for this entry (null for non-payment activities like interest).
  final PaymentMethod? paymentMethod;

  /// Optional descriptive memo or note attached to this entry.
  final String? note;

  /// Month the contribution is for; defaults to the month of [occurredAt].
  final DateTime? periodMonth;

  /// This entry is a reversal of the entry with this id.
  final String? reversesEntryId;

  /// Normalized period month, defaulting to the month the activity occurred.
  DateTime get effectivePeriodMonth => monthStart(periodMonth ?? occurredAt);

  /// Creates a [MockLedgerEntry].
  const MockLedgerEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.occurredAt,
    required this.magnitudePaisa,
    required this.status,
    this.memberId,
    this.paymentMethod,
    this.note,
    this.periodMonth,
    this.reversesEntryId,
  });

  /// Returns a new entry with its verification [status] changed.
  MockLedgerEntry copyWith({PaymentStatus? status, String? reversesEntryId}) =>
      MockLedgerEntry(
        id: id,
        kind: kind,
        title: title,
        occurredAt: occurredAt,
        magnitudePaisa: magnitudePaisa,
        status: status ?? this.status,
        memberId: memberId,
        paymentMethod: paymentMethod,
        note: note,
        periodMonth: periodMonth,
        reversesEntryId: reversesEntryId ?? this.reversesEntryId,
      );
}

/// A member of the savings group in the mock data store.
class MockRosterMember {
  /// Unique identifier of the member.
  final String id;

  /// Plain name of the member (without suffixes like "(you)").
  final String name;

  /// Set of roles assigned to this member in the group.
  final Set<GroupRole> roles;

  /// Calendar date when the member joined the group.
  final DateTime joinedAt;

  /// Expected periodic contribution in paisa.
  final int expectedPaisa;

  /// The authenticated user id for this roster member, or null for other members.
  ///
  /// This is a mock hack: the real API derives the current-user flag from the auth token.
  final String? userId;
  final DateTime? leftAt;

  /// Creates a [MockRosterMember].
  const MockRosterMember({
    required this.id,
    required this.name,
    required this.roles,
    required this.joinedAt,
    required this.expectedPaisa,
    this.userId,
    this.leftAt,
  });

  /// Returns this member with changed role or membership data.
  MockRosterMember copyWith({
    Set<GroupRole>? roles,
    DateTime? leftAt,
    bool clearLeftAt = false,
  }) => MockRosterMember(
    id: id,
    name: name,
    roles: roles ?? this.roles,
    joinedAt: joinedAt,
    expectedPaisa: expectedPaisa,
    userId: userId,
    leftAt: clearLeftAt ? null : (leftAt ?? this.leftAt),
  );
}

/// Canonical group metadata and owned records for the mock data layer.
///
/// A single [MockGroupData] represents everything accessible to a member of that
/// group: the roster, the ledger entries, and group-level settings.
class MockGroupData {
  /// Unique group identifier.
  final String id;

  /// Human-readable group name.
  final String name;

  /// Expected monthly contribution per member in paisa.
  final int expectedPaisa;

  /// Day of month when contributions are due.
  final int dueDay;

  /// Date the group was created.
  final DateTime createdAt;

  /// Roster members for this group.
  final List<MockRosterMember> roster;

  /// Ledger entries owned by this group.
  final List<MockLedgerEntry> entries;

  /// Creates a [MockGroupData].
  const MockGroupData({
    required this.id,
    required this.name,
    required this.expectedPaisa,
    required this.dueDay,
    required this.createdAt,
    required this.roster,
    required this.entries,
  });

  List<MockRosterMember> get activeRoster =>
      roster.where((member) => member.leftAt == null).toList();

  MockRosterMember? findMember(String id) {
    for (final member in roster) {
      if (member.id == id) return member;
    }
    return null;
  }
}

/// Active period start date (first day of November 2026).
final DateTime kMockPeriodStart = DateTime(2026, 11, 1);

/// Active period contribution due date (5th of November 2026).
final DateTime kMockDueDate = DateTime(2026, 11, 5);

/// Canonical mock member roster for Himalayan Crew.
final List<MockRosterMember> kMockRoster = List.unmodifiable([
  MockRosterMember(
    id: 'm1',
    name: 'Nirvan',
    roles: const {GroupRole.owner, GroupRole.treasurer},
    joinedAt: DateTime(2026, 9, 1),
    expectedPaisa: 700 * 100,
    userId: 'u-demo',
  ),
  MockRosterMember(
    id: 'm2',
    name: 'Sita',
    roles: const {GroupRole.member},
    joinedAt: DateTime(2026, 9, 1),
    expectedPaisa: 700 * 100,
  ),
  MockRosterMember(
    id: 'm3',
    name: 'Ram',
    roles: const {GroupRole.member},
    joinedAt: DateTime(2026, 9, 1),
    expectedPaisa: 700 * 100,
  ),
  MockRosterMember(
    id: 'm4',
    name: 'Hari',
    roles: const {GroupRole.member},
    joinedAt: DateTime(2026, 9, 1),
    expectedPaisa: 700 * 100,
  ),
]);

/// Canonical mock ledger entries representing historical activity.
final List<MockLedgerEntry> kMockDefaultEntries = List.unmodifiable([
  // September 2026 — 4 contributions, all verified
  MockLedgerEntry(
    id: 'e01',
    kind: ActivityKind.contribution,
    title: "Nirvan's contribution",
    occurredAt: DateTime(2026, 9, 1),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm1',
    paymentMethod: PaymentMethod.esewa,
  ),
  MockLedgerEntry(
    id: 'e02',
    kind: ActivityKind.contribution,
    title: "Sita's contribution",
    occurredAt: DateTime(2026, 9, 2),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm2',
    paymentMethod: PaymentMethod.khalti,
  ),
  MockLedgerEntry(
    id: 'e03',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 9, 3),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm3',
    paymentMethod: PaymentMethod.bankTransfer,
  ),
  MockLedgerEntry(
    id: 'e04',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 9, 4),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm4',
    paymentMethod: PaymentMethod.cash,
  ),
  // October 2026 — 4 contributions, verified
  MockLedgerEntry(
    id: 'e05',
    kind: ActivityKind.contribution,
    title: "Nirvan's contribution",
    occurredAt: DateTime(2026, 10, 1),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm1',
    paymentMethod: PaymentMethod.esewa,
  ),
  MockLedgerEntry(
    id: 'e06',
    kind: ActivityKind.contribution,
    title: "Sita's contribution",
    occurredAt: DateTime(2026, 10, 2),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm2',
    paymentMethod: PaymentMethod.khalti,
  ),
  MockLedgerEntry(
    id: 'e07',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 10, 3),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm3',
    paymentMethod: PaymentMethod.bankTransfer,
  ),
  MockLedgerEntry(
    id: 'e08',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 10, 4),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm4',
    paymentMethod: PaymentMethod.cash,
  ),
  // October 2026 — bank interest, verified
  MockLedgerEntry(
    id: 'e09',
    kind: ActivityKind.interest,
    title: 'Bank interest',
    occurredAt: DateTime(2026, 10, 28),
    magnitudePaisa: 100 * 100,
    status: PaymentStatus.verified,
    note: 'Savings account interest',
  ),
  // October 2026 — group expense, verified
  MockLedgerEntry(
    id: 'e10',
    kind: ActivityKind.expense,
    title: 'Group dinner',
    occurredAt: DateTime(2026, 10, 30),
    magnitudePaisa: 500 * 100,
    status: PaymentStatus.verified,
    paymentMethod: PaymentMethod.cash,
    note: 'Monthly group dinner',
  ),
  // November 2026 — 3 verified, 1 pending
  MockLedgerEntry(
    id: 'e11',
    kind: ActivityKind.contribution,
    title: "Nirvan's contribution",
    occurredAt: DateTime(2026, 11, 1),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm1',
    paymentMethod: PaymentMethod.esewa,
  ),
  MockLedgerEntry(
    id: 'e12',
    kind: ActivityKind.contribution,
    title: "Sita's contribution",
    occurredAt: DateTime(2026, 11, 2),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm2',
    paymentMethod: PaymentMethod.khalti,
  ),
  MockLedgerEntry(
    id: 'e13',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 11, 3),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.verified,
    memberId: 'm3',
    paymentMethod: PaymentMethod.bankTransfer,
  ),
  MockLedgerEntry(
    id: 'e14',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 11, 4),
    magnitudePaisa: 700 * 100,
    status: PaymentStatus.pendingVerification,
    memberId: 'm4',
    paymentMethod: PaymentMethod.cash,
  ),
]);

/// Canonical mock groups map with the single default group 'g1'.
final Map<String, MockGroupData> kMockGroups = {
  'g1': MockGroupData(
    id: 'g1',
    name: 'Himalayan Crew',
    expectedPaisa: 700 * 100,
    dueDay: 5,
    createdAt: DateTime(2026, 9, 1),
    roster: kMockRoster,
    entries: kMockDefaultEntries,
  ),
};
