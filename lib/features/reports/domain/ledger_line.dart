import '../../../shared/enums/activity_kind.dart';
import '../../../shared/enums/payment_status.dart';
import '../../../shared/models/money.dart';

/// Read-only, normalized ledger data used by report builders.
class LedgerLine {
  final String id;
  final ActivityKind kind;
  final PaymentStatus status;
  final Money amount;
  final Money signed;
  final DateTime occurredAt;
  final DateTime? periodMonth;
  final String? memberId;
  final String title;
  final String? reversesId;

  const LedgerLine({
    required this.id,
    required this.kind,
    required this.status,
    required this.amount,
    required this.signed,
    required this.occurredAt,
    required this.periodMonth,
    required this.memberId,
    required this.title,
    required this.reversesId,
  });

  bool get isVerified => status == PaymentStatus.verified;

  @override
  bool operator ==(Object other) =>
      other is LedgerLine &&
      other.id == id &&
      other.kind == kind &&
      other.status == status &&
      other.amount == amount &&
      other.signed == signed &&
      other.occurredAt == occurredAt &&
      other.periodMonth == periodMonth &&
      other.memberId == memberId &&
      other.title == title &&
      other.reversesId == reversesId;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    status,
    amount,
    signed,
    occurredAt,
    periodMonth,
    memberId,
    title,
    reversesId,
  );
}
