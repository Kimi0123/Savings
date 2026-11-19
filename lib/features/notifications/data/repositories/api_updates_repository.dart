import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../domain/entities/update_item.dart';
import '../../domain/repositories/updates_repository.dart';

/// API-backed implementation of [UpdatesRepository].
class ApiUpdatesRepository implements UpdatesRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  const ApiUpdatesRepository({required this.client});

  ApiClient get _client => client;

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async {
    try {
      final json = await _client.get('/groups/$groupId/updates');
      final updatesRaw = json['updates'];
      if (updatesRaw is! List) {
        throw const ApiException(
          code: 'invalid_response',
          message: 'Received an unexpected response from the server.',
        );
      }
      return updatesRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const ApiException(
            code: 'invalid_response',
            message: 'Received an unexpected response from the server.',
          );
        }
        return _mapUpdateItem(item);
      }).toList();
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> markRead({
    required String groupId,
    required List<String> ids,
  }) async {
    if (ids.isEmpty) return;
    // The API enforces a maximum of 50 IDs per request.
    const batchSize = 50;
    try {
      for (var i = 0; i < ids.length; i += batchSize) {
        final chunk = ids.sublist(
          i,
          i + batchSize > ids.length ? ids.length : i + batchSize,
        );
        await _client.post(
          '/groups/$groupId/updates/read',
          body: {'ids': chunk},
        );
      }
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> markAllRead({required String groupId}) async {
    try {
      await _client.post('/groups/$groupId/updates/read-all', body: {});
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  UpdateItem _mapUpdateItem(Map<String, dynamic> json) {
    try {
      final id = json['id'] as String;
      final kindStr = json['kind'] as String;
      final kind = UpdateKind.values.byName(kindStr);
      final title = json['title'] as String;
      final body = json['body'] as String;
      final createdAt = parseUtcInstant(json['createdAt'] as String);
      final isRead = json['isRead'] as bool;
      final targetJson = json['target'];
      final target = targetJson is Map<String, dynamic>
          ? _mapTarget(targetJson)
          : const UpdateTarget.none();
      return UpdateItem(
        id: id,
        kind: kind,
        title: title,
        body: body,
        createdAt: createdAt,
        isRead: isRead,
        target: target,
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

  UpdateTarget _mapTarget(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    return switch (type) {
      'payments' => const UpdateTarget.payments(),
      'verifyPayments' => const UpdateTarget.verifyPayments(),
      'approvalDetail' => UpdateTarget.approvalDetail(
        json['approvalId'] as String,
      ),
      'reconciliation' => const UpdateTarget.reconciliation(),
      'contributions' => const UpdateTarget.contributions(),
      _ => const UpdateTarget.none(),
    };
  }

  Object _mapException(ApiException e) {
    return switch (e.code) {
      'forbidden' => const PermissionDeniedException(),
      'group_not_found' => const GroupAccessException(),
      _ => ApiErrorMapper.map(e),
    };
  }
}
