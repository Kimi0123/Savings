import '../entities/dashboard_summary.dart';

/// Contract for fetching group dashboard summary information.
abstract interface class DashboardRepository {
  /// Retrieves the current [DashboardSummary] snapshot for [groupId].
  Future<DashboardSummary> getDashboardSummary({required String groupId});
}
