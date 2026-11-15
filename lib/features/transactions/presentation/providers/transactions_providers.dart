import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../notifications/presentation/providers/updates_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../data/repositories/api_transactions_repository.dart';
import '../../data/repositories/mock_transactions_repository.dart';
import '../../domain/entities/activity_filter.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/repositories/transactions_repository.dart';

/// Direct provider for the API-backed [TransactionsRepository].
final apiTransactionsRepositoryProvider = Provider<TransactionsRepository>((
  ref,
) {
  return ApiTransactionsRepository(client: ref.watch(apiClientProvider));
});

/// Provider exposing the active [TransactionsRepository] instance.
final transactionsRepositoryProvider = Provider<TransactionsRepository>((ref) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiTransactionsRepositoryProvider);
  }
  final store = ref.watch(mockGroupStoreProvider);
  final authState = ref.watch(authControllerProvider);
  return MockTransactionsRepository(
    store: store,
    groups: store.groups,
    currentUser: () => switch (authState) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

/// Auto-disposing provider fetching all transactions.
final transactionsProvider =
    FutureProvider.autoDispose<List<TransactionRecord>>((ref) async {
      final groupId = requireGroupId(ref);
      final repository = ref.watch(transactionsRepositoryProvider);
      return repository.getTransactions(groupId: groupId);
    }, retry: noAutoRetry);

/// Auto-disposing family provider fetching details for a transaction by its id.
final transactionDetailProvider = FutureProvider.autoDispose
    .family<TransactionRecord?, String>((ref, transactionId) async {
      final groupId = requireGroupId(ref);
      final repository = ref.watch(transactionsRepositoryProvider);
      return repository.getTransaction(
        groupId: groupId,
        transactionId: transactionId,
      );
    }, retry: noAutoRetry);

/// In-memory notifier managing active activity filters.
class ActivityFilterNotifier extends Notifier<ActivityFilter> {
  @override
  ActivityFilter build() {
    ref.watch(currentUserIdProvider);
    return const ActivityFilter.none();
  }

  /// Updates the filtered activity kind, or clears it if `null`.
  void setKind(ActivityKind? kind) {
    state = state.copyWith(kind: kind, clearKind: kind == null);
  }

  /// Updates the filtered payment status, or clears it if `null`.
  void setStatus(PaymentStatus? status) {
    state = state.copyWith(status: status, clearStatus: status == null);
  }

  /// Resets all filter criteria.
  void clear() {
    state = const ActivityFilter.none();
  }
}

/// In-memory provider holding the active [ActivityFilter].
final activityFilterProvider =
    NotifierProvider<ActivityFilterNotifier, ActivityFilter>(
      ActivityFilterNotifier.new,
    );

void _invalidateTransactionReads(
  Ref ref, {
  required TransactionRecord changed,
  String? alsoChangedId,
}) {
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(transactionsProvider);
  ref.invalidate(transactionDetailProvider(changed.id));
  if (alsoChangedId != null) {
    ref.invalidate(transactionDetailProvider(alsoChangedId));
  }
  ref.invalidate(updatesProvider);
  ref.invalidate(profileProvider);
}

/// Records ledger entries while preventing duplicate in-flight requests.
class RecordTransactionController extends Notifier<bool> {
  final _slot = IdempotencySlot();

  @override
  bool build() => false;

  /// Records a Treasurer-approved interest or expense entry.
  Future<void> record({
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
    String? idempotencyKey,
  }) async {
    if (state) return;
    state = true;
    final fingerprint =
        '${kind.name}|${amount.paisa}|${occurredAt.year}-${occurredAt.month}-${occurredAt.day}|${title.trim()}|${note?.trim() ?? ''}|${method?.name ?? ''}';
    final key = idempotencyKey ?? _slot.getOrCreateKey(fingerprint);
    try {
      final result = await ref
          .read(transactionsRepositoryProvider)
          .recordTransaction(
            groupId: requireGroupId(ref),
            kind: kind,
            amount: amount,
            occurredAt: occurredAt,
            title: title,
            note: note,
            method: method,
            idempotencyKey: key,
          );
      _slot.reset();
      if (ref.mounted) _invalidateTransactionReads(ref, changed: result);
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        _slot.onNetworkError();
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

/// Provider exposing the in-flight state for transaction recording.
final recordTransactionControllerProvider =
    NotifierProvider<RecordTransactionController, bool>(
      RecordTransactionController.new,
    );

/// Reverses ledger entries while preventing duplicate in-flight requests.
class ReverseTransactionController extends Notifier<bool> {
  final _slots = IdempotencySlotMap();

  @override
  bool build() => false;

  /// Appends a linked reversal and invalidates both affected transaction details.
  Future<void> reverse({
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  }) async {
    if (state) return;
    state = true;
    final fingerprint = reason.trim();
    final key =
        idempotencyKey ?? _slots.getOrCreateKey(transactionId, fingerprint);
    try {
      final result = await ref
          .read(transactionsRepositoryProvider)
          .reverseTransaction(
            groupId: requireGroupId(ref),
            transactionId: transactionId,
            reason: reason,
            idempotencyKey: key,
          );
      _slots.reset(transactionId);
      if (ref.mounted) {
        _invalidateTransactionReads(
          ref,
          changed: result,
          alsoChangedId: transactionId,
        );
      }
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        _slots.onNetworkError(transactionId);
      } else {
        _slots.reset(transactionId);
      }
      rethrow;
    } catch (_) {
      _slots.reset(transactionId);
      rethrow;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

/// Provider exposing the in-flight state for transaction reversals.
final reverseTransactionControllerProvider =
    NotifierProvider<ReverseTransactionController, bool>(
      ReverseTransactionController.new,
    );
