import '../reconciliation.dart';
import '../../../../shared/models/money.dart';

abstract interface class ReconciliationRepository {
  Future<List<Reconciliation>> getReconciliations({required String groupId});

  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  });

  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  });
}
