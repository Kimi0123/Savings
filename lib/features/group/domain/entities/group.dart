import '../../../../shared/models/money.dart';

/// Represents a savings group and its key attributes.
class Group {
  /// Unique identifier of the group.
  final String id;

  /// Human-readable name of the group.
  final String name;

  /// Expected monthly contribution amount per member.
  final Money monthlyContribution;

  /// Day of the month on which contributions are due (1..31).
  final int dueDay;

  /// Calendar date when the group was created.
  final DateTime createdAt;

  /// Number of members currently in the group.
  final int memberCount;

  /// Creates a [Group].
  const Group({
    required this.id,
    required this.name,
    required this.monthlyContribution,
    required this.dueDay,
    required this.createdAt,
    required this.memberCount,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Group &&
        other.id == id &&
        other.name == name &&
        other.monthlyContribution == monthlyContribution &&
        other.dueDay == dueDay &&
        other.createdAt == createdAt &&
        other.memberCount == memberCount;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    monthlyContribution,
    dueDay,
    createdAt,
    memberCount,
  );
}
