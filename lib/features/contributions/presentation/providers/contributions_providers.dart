import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/repositories/mock_contributions_repository.dart';
import '../../domain/entities/contribution_period.dart';
import '../../domain/repositories/contributions_repository.dart';

/// Provider exposing the active [ContributionsRepository] implementation.
final contributionsRepositoryProvider = Provider<ContributionsRepository>((
  ref,
) {
  final userId = ref.watch(currentUserIdProvider);
  return MockContributionsRepository(
    groups: ref.watch(mockGroupStoreProvider).groups,
    currentUserId: () => userId,
  );
});

/// Loads all available contribution periods newest first.
final contributionPeriodsProvider =
    FutureProvider.autoDispose<List<ContributionPeriodSummary>>((ref) async {
      final groupId = requireGroupId(ref);
      final repository = ref.watch(contributionsRepositoryProvider);
      return repository.getPeriods(groupId: groupId);
    }, retry: noAutoRetry);

/// Loads one contribution period and its member obligations.
final contributionPeriodProvider = FutureProvider.autoDispose
    .family<ContributionPeriodDetail?, String>((ref, periodId) async {
      final groupId = requireGroupId(ref);
      final repository = ref.watch(contributionsRepositoryProvider);
      return repository.getPeriod(groupId: groupId, periodId: periodId);
    }, retry: noAutoRetry);
