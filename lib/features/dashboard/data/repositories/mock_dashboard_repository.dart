import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/models/money.dart';

/// Mock data; replaced by an API-backed repository later.
class MockDashboardRepository implements DashboardRepository {
  /// Artificial delay simulating network latency.
  final Duration latency;

  /// Historical verified ledger entries in integer paisa:
  /// - Two earlier fully-verified contribution months (4 x 700 = 2,800 each)
  /// - Bank interest (+100)
  /// - Group expense (-500)
  static const List<int> _historicVerifiedLedgerPaisa = [
    2800 * 100,
    2800 * 100,
    100 * 100,
    -500 * 100,
  ];

  static const List<MemberPaymentStatus> _mockMembers = [
    MemberPaymentStatus(
      memberId: 'm1',
      displayName: 'Nirvan (you)',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.verified,
    ),
    MemberPaymentStatus(
      memberId: 'm2',
      displayName: 'Sita',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.verified,
    ),
    MemberPaymentStatus(
      memberId: 'm3',
      displayName: 'Ram',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.verified,
    ),
    MemberPaymentStatus(
      memberId: 'm4',
      displayName: 'Hari',
      expectedAmount: Money.paisa(700 * 100),
      status: PaymentStatus.pendingVerification,
    ),
  ];

  /// Optional member status list for testing varied distribution scenarios.
  final List<MemberPaymentStatus>? members;

  /// Creates a [MockDashboardRepository] with configurable [latency] and optional [members].
  const MockDashboardRepository({
    this.latency = const Duration(milliseconds: 400),
    this.members,
  });

  @override
  Future<DashboardSummary> getDashboardSummary() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }

    final activeMembers = members ?? _mockMembers;

    // Compute verified contributions in the active period
    final verifiedThisPeriodPaisa = activeMembers
        .where((m) => m.status == PaymentStatus.verified)
        .fold<int>(0, (acc, m) => acc + m.expectedAmount.paisa);

    // Derive total verified balance strictly from verified ledger entries
    final totalVerifiedPaisa =
        _historicVerifiedLedgerPaisa.fold<int>(
          0,
          (acc, amount) => acc + amount,
        ) +
        verifiedThisPeriodPaisa;

    // Derive pending amount: strictly excluded from verified balance
    final pendingPaisa = activeMembers
        .where((m) => m.status == PaymentStatus.pendingVerification)
        .fold<int>(0, (acc, m) => acc + m.expectedAmount.paisa);

    final monthlyTargetPaisa = activeMembers.fold<int>(
      0,
      (acc, m) => acc + m.expectedAmount.paisa,
    );

    return DashboardSummary(
      groupName: 'Himalayan Crew',
      periodStart: DateTime(2026, 11, 1),
      dueDate: DateTime(2026, 11, 5),
      verifiedBalance: Money.paisa(totalVerifiedPaisa),
      pendingAmount: Money.paisa(pendingPaisa),
      monthlyTarget: Money.paisa(monthlyTargetPaisa),
      verifiedThisPeriod: Money.paisa(verifiedThisPeriodPaisa),
      members: activeMembers,
    );
  }
}
