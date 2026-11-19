import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/repositories/api_contributions_repository.dart';
import '../../data/repositories/mock_contributions_repository.dart';
import '../../domain/entities/contribution_period.dart';
import '../../domain/repositories/contributions_repository.dart';

/// Viewer-specific verified contribution total and current-period status.
typedef ViewerContributionSummary = ({
  Money verifiedTotal,
  PaymentStatus? currentStatus,
});

/// Direct provider for the API-backed [ContributionsRepository].
final apiContributionsRepositoryProvider = Provider<ContributionsRepository>((
  ref,
) {
  return ApiContributionsRepository(client: ref.watch(apiClientProvider));
});

/// Provider exposing the active [ContributionsRepository] implementation.
final contributionsRepositoryProvider = Provider<ContributionsRepository>((
  ref,
) {
  if (ref.watch(apiEnabledProvider)) {
    return ref.watch(apiContributionsRepositoryProvider);
  }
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

/// Loads the viewer's obligations across periods to derive their contribution
/// total and current-period status.
final viewerContributionSummaryProvider =
    FutureProvider.autoDispose<ViewerContributionSummary?>((ref) async {
      final periods = await ref.watch(contributionPeriodsProvider.future);
      if (periods.isEmpty) return null;

      final groupId = requireGroupId(ref);
      final repository = ref.watch(contributionsRepositoryProvider);
      final details = await Future.wait(
        periods.map(
          (period) =>
              repository.getPeriod(groupId: groupId, periodId: period.id),
        ),
      );

      var verifiedPaisa = 0;
      var hasObligations = false;
      PaymentStatus? currentStatus;
      for (final detail in details) {
        if (detail == null) continue;
        for (final obligation in detail.obligations) {
          if (!obligation.isCurrentUser) continue;
          hasObligations = true;
          if (obligation.status == PaymentStatus.verified) {
            verifiedPaisa += obligation.paid.paisa;
          }
          if (detail.summary.isCurrent) currentStatus = obligation.status;
        }
      }

      if (!hasObligations) return null;
      return (
        verifiedTotal: Money.paisa(verifiedPaisa),
        currentStatus: currentStatus,
      );
    }, retry: noAutoRetry);
