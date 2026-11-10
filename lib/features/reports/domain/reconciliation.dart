import '../../../../shared/models/money.dart';

/// One immutable bank-to-ledger comparison.
class Reconciliation {
  final String id;
  final DateTime statementDate;
  final Money bankBalance;
  final Money recordedBalance;
  final Money difference;
  final String? note;
  final String recordedByName;
  final DateTime recordedAt;

  const Reconciliation({
    required this.id,
    required this.statementDate,
    required this.bankBalance,
    required this.recordedBalance,
    required this.difference,
    required this.note,
    required this.recordedByName,
    required this.recordedAt,
  });

  bool get isMatched => difference.isZero;
}

enum ReconciliationErrorCode { alreadyRecorded, invalidInput }

class ReconciliationException implements Exception {
  final ReconciliationErrorCode code;

  const ReconciliationException(this.code);

  @override
  String toString() => 'ReconciliationException';
}
