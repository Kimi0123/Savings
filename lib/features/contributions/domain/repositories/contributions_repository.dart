import '../entities/contribution_period.dart';

/// Contract for reading contribution periods and their member obligations.
abstract interface class ContributionsRepository {
  /// Returns periods newest first for the group identified by [groupId].
  Future<List<ContributionPeriodSummary>> getPeriods({required String groupId});

  /// Returns one period's summary and obligations, or null if its id is unknown
  /// or invalid.
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  });
}
