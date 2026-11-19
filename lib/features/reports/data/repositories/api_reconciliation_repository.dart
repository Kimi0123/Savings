import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/models/money.dart';
import '../../domain/reconciliation.dart';
import '../../domain/repositories/reconciliation_repository.dart';

/// API-backed implementation of [ReconciliationRepository].
class ApiReconciliationRepository implements ReconciliationRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  const ApiReconciliationRepository({required this.client});

  ApiClient get _client => client;

  @override
  Future<List<Reconciliation>> getReconciliations({
    required String groupId,
  }) async {
    try {
      final list = await _client.getList('/groups/$groupId/reconciliations');
      return list.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        return _mapReconciliation(item);
      }).toList();
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<Money> getRecordedBalance({
    required String groupId,
    required DateTime date,
  }) async {
    try {
      final dateStr = serializeStatementDate(date);
      final res = await _client.get(
        '/groups/$groupId/reconciliations/recorded-balance',
        queryParameters: {'date': dateStr},
      );
      final balancePaisa = res['recordedBalancePaisa'];
      if (balancePaisa is! int) {
        throw const FormatException('recordedBalancePaisa must be an int');
      }
      return Money.paisa(balancePaisa);
    } on ApiException catch (e) {
      throw _mapException(e);
    } catch (_) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
  }

  @override
  Future<Reconciliation> recordReconciliation({
    required String groupId,
    required DateTime statementDate,
    required Money bankBalance,
    String? note,
    String? idempotencyKey,
  }) async {
    try {
      final body = <String, dynamic>{
        'statementDate': serializeStatementDate(statementDate),
        'bankBalancePaisa': bankBalance.paisa,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      };
      final res = await _client.post(
        '/groups/$groupId/reconciliations',
        body: body,
        idempotencyKey: idempotencyKey,
      );
      return _mapReconciliation(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  Reconciliation _mapReconciliation(Map<String, dynamic> json) {
    try {
      final id = json['id'] as String;
      final statementDateRaw = json['statementDate'] as String;
      final parsedDate = DateTime.parse(statementDateRaw);
      final statementDate = DateTime(
        parsedDate.year,
        parsedDate.month,
        parsedDate.day,
      );

      final bankBalancePaisa = json['bankBalancePaisa'];
      if (bankBalancePaisa is! int) {
        throw const FormatException('bankBalancePaisa must be an int');
      }
      final recordedBalancePaisa = json['recordedBalancePaisa'];
      if (recordedBalancePaisa is! int) {
        throw const FormatException('recordedBalancePaisa must be an int');
      }
      final differencePaisa = json['differencePaisa'];
      if (differencePaisa is! int) {
        throw const FormatException('differencePaisa must be an int');
      }

      final note = json['note'] as String?;
      final recordedByName = json['recordedByName'] as String;
      final recordedAt = parseUtcInstant(json['recordedAt'] as String);

      return Reconciliation(
        id: id,
        statementDate: statementDate,
        bankBalance: Money.paisa(bankBalancePaisa),
        recordedBalance: Money.paisa(recordedBalancePaisa),
        difference: Money.paisa(differencePaisa),
        note: note,
        recordedByName: recordedByName,
        recordedAt: recordedAt,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        code: 'invalid_response',
        message: 'Received an unexpected response from the server.',
      );
    }
  }

  Object _mapException(ApiException e) {
    return switch (e.code) {
      'invalid_statement_date' || 'invalid_reconciliation_input' =>
        const ReconciliationException(ReconciliationErrorCode.invalidInput),
      'reconciliation_already_recorded' => const ReconciliationException(
        ReconciliationErrorCode.alreadyRecorded,
      ),
      'forbidden' => const PermissionDeniedException(),
      'group_not_found' => const GroupAccessException(),
      _ => ApiErrorMapper.map(e),
    };
  }
}
