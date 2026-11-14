import '../../../../shared/enums/activity_kind.dart';
import '../report_entities.dart';

/// Contract for read-only financial reports.
abstract interface class ReportsRepository {
  Future<MonthlyReport> getMonthlyReport({
    required String groupId,
    required DateTime month,
  });

  Future<MemberReport> getMemberReport({
    required String groupId,
    required DateTime month,
  });

  Future<AnnualReport> getAnnualReport({
    required String groupId,
    required int year,
    required DateTime lastMonth,
  });

  Future<OutflowReport> getOutflowReport({
    required String groupId,
    required int year,
    required ActivityKind kind,
  });
}
