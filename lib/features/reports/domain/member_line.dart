/// Read-only roster data used to derive member obligations.
class ReportMember {
  final String id;
  final String name;
  final DateTime joinedAt;
  final DateTime? leftAt;

  const ReportMember({
    required this.id,
    required this.name,
    required this.joinedAt,
    required this.leftAt,
  });

  @override
  bool operator ==(Object other) =>
      other is ReportMember &&
      other.id == id &&
      other.name == name &&
      other.joinedAt == joinedAt &&
      other.leftAt == leftAt;

  @override
  int get hashCode => Object.hash(id, name, joinedAt, leftAt);
}
