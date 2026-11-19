import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/models/money.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../members/presentation/providers/members_providers.dart';
import '../../../notifications/presentation/providers/updates_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../transactions/presentation/providers/transactions_providers.dart';
import '../../data/repositories/api_approvals_repository.dart';
import '../../data/repositories/mock_approvals_repository.dart';
import '../../domain/entities/approval_request.dart';
import '../../domain/repositories/approvals_repository.dart';

/// Direct provider for the API-backed [ApprovalsRepository].
final apiApprovalsRepositoryProvider = Provider<ApprovalsRepository>((ref) {
  return ApiApprovalsRepository(client: ref.watch(apiClientProvider));
});

/// Direct provider for the mock [ApprovalsRepository].
final mockApprovalsRepositoryProvider = Provider<ApprovalsRepository>((ref) {
  final store = ref.watch(mockGroupStoreProvider);
  final auth = ref.watch(authControllerProvider);
  return MockApprovalsRepository(
    store: store,
    groups: store.groups,
    currentUser: () => switch (auth) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Provider exposing the active [ApprovalsRepository] instance.
final approvalsRepositoryProvider = Provider<ApprovalsRepository>((ref) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiApprovalsRepositoryProvider);
  }
  return ref.watch(mockApprovalsRepositoryProvider);
});

final approvalsProvider = FutureProvider.autoDispose<List<ApprovalRequest>>((
  ref,
) async {
  final groupId = requireGroupId(ref);
  return ref.watch(approvalsRepositoryProvider).getApprovals(groupId: groupId);
}, retry: noAutoRetry);

final approvalProvider = FutureProvider.autoDispose
    .family<ApprovalRequest?, String>((ref, requestId) async {
      final groupId = requireGroupId(ref);
      return ref
          .watch(approvalsRepositoryProvider)
          .getApproval(groupId: groupId, requestId: requestId);
    }, retry: noAutoRetry);

void _invalidate(Ref ref, String? requestId) {
  ref.invalidate(approvalsProvider);
  if (requestId != null) ref.invalidate(approvalProvider(requestId));
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(transactionsProvider);
  ref.invalidate(membersProvider);
  ref.invalidate(updatesProvider);
  ref.invalidate(profileProvider);
}

class CreateApprovalController extends Notifier<bool> {
  final _slot = IdempotencySlot();

  @override
  bool build() => false;

  Future<ApprovalRequest?> create({
    required ActivityKind kind,
    required Money amount,
    required String title,
    required String payee,
    String? description,
    String? idempotencyKey,
  }) async {
    if (state) return null;
    state = true;
    final fingerprint =
        '${kind.name}|${amount.paisa}|${title.trim()}|${payee.trim()}|${description?.trim() ?? ''}';
    final key = idempotencyKey ?? _slot.getOrCreateKey(fingerprint);
    try {
      final result = await ref
          .read(approvalsRepositoryProvider)
          .createApproval(
            groupId: requireGroupId(ref),
            kind: kind,
            amount: amount,
            title: title,
            payee: payee,
            description: description,
            idempotencyKey: key,
          );
      _slot.reset();
      if (ref.mounted) _invalidate(ref, result.id);
      return result;
    } on ApiException catch (e) {
      if (isUnknownOutcome(e)) {
        _slot.onUnknownOutcome();
      } else {
        _slot.reset();
      }
      rethrow;
    } catch (_) {
      _slot.reset();
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

class VoteApprovalController extends Notifier<bool> {
  final _slots = IdempotencySlotMap();

  @override
  bool build() => false;

  Future<ApprovalRequest?> vote({
    required String requestId,
    required ApprovalVoteChoice choice,
    String? idempotencyKey,
  }) async {
    if (state) return null;
    state = true;
    final slotId = '$requestId:vote:${choice.name}';
    final fingerprint = choice.name;
    final key = idempotencyKey ?? _slots.getOrCreateKey(slotId, fingerprint);
    try {
      final result = await ref
          .read(approvalsRepositoryProvider)
          .vote(
            groupId: requireGroupId(ref),
            requestId: requestId,
            choice: choice,
            idempotencyKey: key,
          );
      _slots.reset(slotId);
      if (ref.mounted) _invalidate(ref, requestId);
      return result;
    } on ApiException catch (e) {
      if (isUnknownOutcome(e)) {
        _slots.onUnknownOutcome(slotId);
      } else {
        _slots.reset(slotId);
      }
      rethrow;
    } catch (_) {
      _slots.reset(slotId);
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

class CancelApprovalController extends Notifier<bool> {
  final _slots = IdempotencySlotMap();

  @override
  bool build() => false;

  Future<ApprovalRequest?> cancel(
    String requestId, {
    String? idempotencyKey,
  }) async {
    if (state) return null;
    state = true;
    final slotId = '$requestId:cancel';
    final fingerprint = requestId;
    final key = idempotencyKey ?? _slots.getOrCreateKey(slotId, fingerprint);
    try {
      final result = await ref
          .read(approvalsRepositoryProvider)
          .cancelApproval(
            groupId: requireGroupId(ref),
            requestId: requestId,
            idempotencyKey: key,
          );
      _slots.reset(slotId);
      if (ref.mounted) _invalidate(ref, requestId);
      return result;
    } on ApiException catch (e) {
      if (isUnknownOutcome(e)) {
        _slots.onUnknownOutcome(slotId);
      } else {
        _slots.reset(slotId);
      }
      rethrow;
    } catch (_) {
      _slots.reset(slotId);
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

class ExecuteApprovalController extends Notifier<bool> {
  final _slots = IdempotencySlotMap();

  @override
  bool build() => false;

  Future<ApprovalRequest?> execute({
    required String requestId,
    PaymentMethod? method,
    String? idempotencyKey,
  }) async {
    if (state) return null;
    state = true;
    final slotId = '$requestId:execute';
    final fingerprint = method?.name ?? '';
    final key = idempotencyKey ?? _slots.getOrCreateKey(slotId, fingerprint);
    try {
      final result = await ref
          .read(approvalsRepositoryProvider)
          .executeApproval(
            groupId: requireGroupId(ref),
            requestId: requestId,
            method: method,
            idempotencyKey: key,
          );
      _slots.reset(slotId);
      if (ref.mounted) _invalidate(ref, requestId);
      return result;
    } on ApiException catch (e) {
      if (isUnknownOutcome(e)) {
        _slots.onUnknownOutcome(slotId);
      } else {
        _slots.reset(slotId);
      }
      rethrow;
    } catch (_) {
      _slots.reset(slotId);
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final createApprovalControllerProvider =
    NotifierProvider<CreateApprovalController, bool>(
      CreateApprovalController.new,
    );
final voteApprovalControllerProvider =
    NotifierProvider<VoteApprovalController, bool>(VoteApprovalController.new);
final cancelApprovalControllerProvider =
    NotifierProvider<CancelApprovalController, bool>(
      CancelApprovalController.new,
    );
final executeApprovalControllerProvider =
    NotifierProvider<ExecuteApprovalController, bool>(
      ExecuteApprovalController.new,
    );
