import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../data/repositories/mock_transactions_repository.dart';
import '../../domain/entities/activity_filter.dart';
import '../../domain/entities/transaction_record.dart';
import '../../domain/repositories/transactions_repository.dart';

/// Provider exposing the active [TransactionsRepository] instance.
final transactionsRepositoryProvider = Provider<TransactionsRepository>((ref) {
  return MockTransactionsRepository(
    groups: ref.watch(mockGroupStoreProvider).groups,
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
