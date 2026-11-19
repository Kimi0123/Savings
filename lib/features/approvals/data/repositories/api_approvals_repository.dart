/// API-backed implementation of [ApprovalsRepository].
library;

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_error_mapper.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/npt_instant.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/models/money.dart';
import '../../domain/approval_exception.dart';
import '../../domain/entities/approval_request.dart';
import '../../domain/repositories/approvals_repository.dart';

/// Implementation of [ApprovalsRepository] communicating with the REST API.
class ApiApprovalsRepository implements ApprovalsRepository {
  /// HTTP client used to perform API calls.
  final ApiClient client;

  /// Creates an [ApiApprovalsRepository] using [client].
  const ApiApprovalsRepository({required this.client});

  ApiClient get _client => client;

  /// Maximum number of pages to fetch when paginating approvals.
  static const _maxPages = 20;

  /// Number of items to request per page.
  static const _pageLimit = 50;

  @override
  Future<List<ApprovalRequest>> getApprovals({required String groupId}) async {
    try {
      final results = <ApprovalRequest>[];
      String? cursor;
      var pageCount = 0;

      do {
        final queryParameters = <String, String>{'limit': '$_pageLimit'};
        if (cursor != null) queryParameters['cursor'] = cursor;

        final page = await _client.getPage(
          '/groups/$groupId/approvals',
          queryParameters: queryParameters,
        );

        for (final item in page.items) {
          if (item is! Map<String, dynamic>) {
            throw const ApiException(
              code: 'invalid_response',
              message: 'Received an unexpected response from the server.',
            );
          }
          results.add(_mapApprovalRequest(item));
        }

        cursor = page.hasMore ? page.nextCursor : null;
        pageCount++;
      } while (cursor != null && pageCount < _maxPages);

      return results;
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<ApprovalRequest?> getApproval({
    required String groupId,
    required String requestId,
  }) async {
    try {
      final res = await _client.get('/groups/$groupId/approvals/$requestId');
      return _mapApprovalRequest(res);
    } on ApiException catch (e) {
      if (e.code == 'approval_not_found') return null;
      throw _mapException(e);
    }
  }

  @override
  Future<ApprovalRequest> createApproval({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required String title,
    required String payee,
    String? description,
    String? idempotencyKey,
  }) async {
    try {
      final body = <String, dynamic>{
        'kind': kind.name,
        'amountPaisa': amount.paisa,
        'title': title.trim(),
        'payee': payee.trim(),
        if (description != null) 'description': description.trim(),
      };
      final res = await _client.post(
        '/groups/$groupId/approvals',
        body: body,
        idempotencyKey: idempotencyKey,
      );
      return _mapApprovalRequest(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<ApprovalRequest> vote({
    required String groupId,
    required String requestId,
    required ApprovalVoteChoice choice,
    String? idempotencyKey,
  }) async {
    try {
      final body = <String, dynamic>{
        'vote': choice == ApprovalVoteChoice.approve ? 'approve' : 'reject',
      };
      final res = await _client.post(
        '/groups/$groupId/approvals/$requestId/votes',
        body: body,
        idempotencyKey: idempotencyKey,
      );
      return _mapApprovalRequest(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<ApprovalRequest> cancelApproval({
    required String groupId,
    required String requestId,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.post(
        '/groups/$groupId/approvals/$requestId/cancel',
        body: const {},
        idempotencyKey: idempotencyKey,
      );
      return _mapApprovalRequest(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<ApprovalRequest> executeApproval({
    required String groupId,
    required String requestId,
    PaymentMethod? method,
    String? idempotencyKey,
  }) async {
    try {
      final body = <String, dynamic>{if (method != null) 'method': method.name};
      final res = await _client.post(
        '/groups/$groupId/approvals/$requestId/execute',
        body: body,
        idempotencyKey: idempotencyKey,
      );
      return _mapApprovalRequest(res);
    } on ApiException catch (e) {
      throw _mapException(e);
    }
  }

  ApprovalRequest _mapApprovalRequest(Map<String, dynamic> json) {
    try {
      final id = json['id'] as String;
      final kindStr = json['kind'] as String;
      final kind = switch (kindStr) {
        'withdrawal' => ActivityKind.withdrawal,
        'expense' => ActivityKind.expense,
        _ => throw const FormatException('Unknown approval kind'),
      };
      final title = json['title'] as String;
      final payee = json['payee'] as String;
      final description = json['description'] as String?;

      final amountPaisa = json['amountPaisa'];
      if (amountPaisa is! int) {
        throw const FormatException('amountPaisa must be an int');
      }
      final amount = Money.paisa(amountPaisa);

      final requesterMemberId = json['requesterMemberId'] as String;
      final requesterName = json['requesterName'] as String;
      final createdAt = parseUtcInstant(json['createdAt'] as String);
      final expiresAt = parseUtcInstant(json['expiresAt'] as String);

      final statusStr = json['status'] as String;
      final status = switch (statusStr) {
        'open' => ApprovalStatus.open,
        'approved' => ApprovalStatus.approved,
        'rejected' => ApprovalStatus.rejected,
        'cancelled' => ApprovalStatus.cancelled,
        'expired' => ApprovalStatus.expired,
        'executed' => ApprovalStatus.executed,
        _ => throw const FormatException('Unknown approval status'),
      };

      final eligibleCount = json['eligibleCount'];
      if (eligibleCount is! int) {
        throw const FormatException('eligibleCount must be an int');
      }

      final approveCount = json['approveCount'];
      if (approveCount is! int) {
        throw const FormatException('approveCount must be an int');
      }

      final rejectCount = json['rejectCount'];
      if (rejectCount is! int) {
        throw const FormatException('rejectCount must be an int');
      }

      final votesNeeded = json['votesNeeded'];
      if (votesNeeded is! int) {
        throw const FormatException('votesNeeded must be an int');
      }

      final rawVotes = json['votes'];
      if (rawVotes is! List) {
        throw const FormatException('votes must be a List');
      }
      final votes = rawVotes.map((v) {
        if (v is! Map<String, dynamic>) {
          throw const FormatException('vote item must be a Map');
        }
        return _mapVoteRecord(v);
      }).toList();

      final myVoteStr = json['myVote'] as String?;
      final myVote = switch (myVoteStr) {
        'approve' => ApprovalVoteChoice.approve,
        'reject' => ApprovalVoteChoice.reject,
        null => null,
        _ => throw const FormatException('Unknown myVote choice'),
      };

      final isMine = json['isMine'];
      if (isMine is! bool) {
        throw const FormatException('isMine must be a bool');
      }

      final canVote = json['canVote'];
      if (canVote is! bool) {
        throw const FormatException('canVote must be a bool');
      }

      final closedAtRaw = json['closedAt'] as String?;
      final closedAt = closedAtRaw == null
          ? null
          : parseUtcInstant(closedAtRaw);

      final executedTransactionId = json['executedTransactionId'] as String?;

      return ApprovalRequest(
        id: id,
        kind: kind,
        title: title,
        payee: payee,
        description: description,
        amount: amount,
        requesterMemberId: requesterMemberId,
        requesterName: requesterName,
        createdAt: createdAt,
        expiresAt: expiresAt,
        status: status,
        eligibleCount: eligibleCount,
        approveCount: approveCount,
        rejectCount: rejectCount,
        votesNeeded: votesNeeded,
        votes: votes,
        myVote: myVote,
        isMine: isMine,
        canVote: canVote,
        closedAt: closedAt,
        executedTransactionId: executedTransactionId,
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

  ApprovalVoteRecord _mapVoteRecord(Map<String, dynamic> v) {
    final memberId = v['memberId'] as String;
    final memberName = v['memberName'] as String;
    final choiceStr = v['choice'] as String;
    final choice = switch (choiceStr) {
      'approve' => ApprovalVoteChoice.approve,
      'reject' => ApprovalVoteChoice.reject,
      _ => throw const FormatException('Unknown vote choice'),
    };
    final at = parseUtcInstant(v['at'] as String);

    return ApprovalVoteRecord(
      memberId: memberId,
      memberName: memberName,
      choice: choice,
      at: at,
    );
  }

  Object _mapException(ApiException e) {
    return switch (e.code) {
      'invalid_approval_input' => const ApprovalException(
        ApprovalErrorCode.invalidInput,
      ),
      'insufficient_balance' => const ApprovalException(
        ApprovalErrorCode.insufficientBalance,
      ),
      'not_enough_members' => const ApprovalException(
        ApprovalErrorCode.notEnoughMembers,
      ),
      'approval_not_found' => const ApprovalException(
        ApprovalErrorCode.notFound,
      ),
      'approval_not_open' => const ApprovalException(ApprovalErrorCode.notOpen),
      'approval_not_approved' => const ApprovalException(
        ApprovalErrorCode.notApproved,
      ),
      'already_voted' => const ApprovalException(
        ApprovalErrorCode.alreadyVoted,
      ),
      'not_eligible_to_vote' => const ApprovalException(
        ApprovalErrorCode.notEligible,
      ),
      'cannot_vote_on_own_request' || 'cannot_execute_own_request' =>
        const ApprovalException(ApprovalErrorCode.ownRequest),
      'approval_already_executed' => const ApprovalException(
        ApprovalErrorCode.alreadyExecuted,
      ),
      'forbidden' => const PermissionDeniedException(),
      'group_not_found' => const GroupAccessException(),
      _ => ApiErrorMapper.map(e),
    };
  }
}
