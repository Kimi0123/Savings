/// Domain entities representing notification and group updates.
library;

/// The category or classification of an update item.
enum UpdateKind {
  /// General announcements broadcast to group members.
  announcement('Announcement'),

  /// Reminders about pending obligations such as upcoming dues.
  reminder('Reminder'),

  /// Notifications regarding member payment verification events.
  paymentVerification('Payment');

  /// Human-readable label for this update kind.
  final String label;

  const UpdateKind(this.label);
}

/// A single notification or bulletin update item.
class UpdateItem {
  /// Unique identifier of this update item.
  final String id;

  /// Classification of this update.
  final UpdateKind kind;

  /// Short headline or subject of the update.
  final String title;

  /// Detailed descriptive content of the update.
  final String body;

  /// Timestamp when the update was published.
  final DateTime createdAt;

  /// Initial or recorded read state of the update item.
  final bool isRead;

  /// Creates a const [UpdateItem].
  const UpdateItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
  });

  /// Creates a copy of this [UpdateItem] with the given fields replaced.
  UpdateItem copyWith({
    String? id,
    UpdateKind? kind,
    String? title,
    String? body,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return UpdateItem(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UpdateItem &&
        other.id == id &&
        other.kind == kind &&
        other.title == title &&
        other.body == body &&
        other.createdAt == createdAt &&
        other.isRead == isRead;
  }

  @override
  int get hashCode => Object.hash(id, kind, title, body, createdAt, isRead);

  @override
  String toString() =>
      'UpdateItem(id: $id, kind: $kind, title: $title, isRead: $isRead)';
}
