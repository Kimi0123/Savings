/// Domain entities representing notification and group updates.
library;

/// The category or classification of an update item.
enum UpdateKind {
  /// General announcements broadcast to group members.
  announcement('Announcement'),

  /// Reminders about pending obligations such as upcoming dues.
  reminder('Reminder'),

  /// Notifications regarding member payment verification events.
  paymentVerification('Payment'),

  /// Notifications regarding group approvals and voting.
  approval('Approval'),

  /// Notifications regarding statement and ledger reconciliation events.
  reconciliation('Reconciliation');

  /// Human-readable label for this update kind.
  final String label;

  const UpdateKind(this.label);
}

/// Navigation destination associated with an update item.
sealed class UpdateTarget {
  const UpdateTarget();

  /// Navigates to member's payments view.
  const factory UpdateTarget.payments() = _UpdateTargetPayments;

  /// Navigates to treasurer pending reviews view.
  const factory UpdateTarget.verifyPayments() = _UpdateTargetVerifyPayments;

  /// Navigates to an approval request's detail view.
  const factory UpdateTarget.approvalDetail(String approvalId) =
      _UpdateTargetApprovalDetail;

  /// Navigates to bank reconciliation history/entry.
  const factory UpdateTarget.reconciliation() = _UpdateTargetReconciliation;

  /// Navigates to group contributions view.
  const factory UpdateTarget.contributions() = _UpdateTargetContributions;

  /// No interactive navigation target.
  const factory UpdateTarget.none() = _UpdateTargetNone;
}

final class _UpdateTargetPayments extends UpdateTarget {
  const _UpdateTargetPayments();
}

final class _UpdateTargetVerifyPayments extends UpdateTarget {
  const _UpdateTargetVerifyPayments();
}

final class _UpdateTargetApprovalDetail extends UpdateTarget {
  final String approvalId;
  const _UpdateTargetApprovalDetail(this.approvalId);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _UpdateTargetApprovalDetail && other.approvalId == approvalId;

  @override
  int get hashCode => approvalId.hashCode;
}

final class _UpdateTargetReconciliation extends UpdateTarget {
  const _UpdateTargetReconciliation();
}

final class _UpdateTargetContributions extends UpdateTarget {
  const _UpdateTargetContributions();
}

final class _UpdateTargetNone extends UpdateTarget {
  const _UpdateTargetNone();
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

  /// Optional navigation target when the user taps this item.
  final UpdateTarget target;

  /// Creates a const [UpdateItem].
  const UpdateItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
    this.target = const UpdateTarget.none(),
  });

  /// Creates a copy of this [UpdateItem] with the given fields replaced.
  UpdateItem copyWith({
    String? id,
    UpdateKind? kind,
    String? title,
    String? body,
    DateTime? createdAt,
    bool? isRead,
    UpdateTarget? target,
  }) {
    return UpdateItem(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      target: target ?? this.target,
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
        other.isRead == isRead &&
        other.target == target;
  }

  @override
  int get hashCode =>
      Object.hash(id, kind, title, body, createdAt, isRead, target);

  @override
  String toString() =>
      'UpdateItem(id: $id, kind: $kind, title: $title, isRead: $isRead, target: $target)';
}
