import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:broke_travelers/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/dashboard/presentation/screens/home_screen.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/balance_card.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/contribution_progress_card.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/dashboard_skeleton.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/member_payment_status_list.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/recent_activity_card.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/savings_growth_chart.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/upcoming_deadlines_card.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/shared/widgets/app_error_state.dart';

import '../../helpers/test_app.dart';

class _CompleterDashboardRepository implements DashboardRepository {
  final completer = Completer<DashboardSummary>();

  @override
  Future<DashboardSummary> getDashboardSummary({required String groupId}) =>
      completer.future;
}

class _FlakyDashboardRepository implements DashboardRepository {
  int callCount = 0;

  @override
  Future<DashboardSummary> getDashboardSummary({
    required String groupId,
  }) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Network connection timed out');
    }
    return MockDashboardRepository(
      latency: Duration.zero,
    ).getDashboardSummary(groupId: groupId);
  }
}

Widget _buildHomeScreen({
  DashboardRepository? repository,
  DateTime Function()? clock,
  List<Override>? authOverrides,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
}) {
  return ProviderScope(
    overrides: [
      ...authOverrides ?? testAuthOverrides(),
      approvalsRepositoryProvider.overrideWithValue(
        MockApprovalsRepository(latency: Duration.zero),
      ),
      if (repository != null)
        dashboardRepositoryProvider.overrideWithValue(repository),
      if (clock != null) clockProvider.overrideWithValue(clock),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: const HomeScreen(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Disable runtime font fetching to ensure hermetic offline testing.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('HomeScreen', () {
    testWidgets(
      'shows DashboardSkeleton during loading, then renders dashboard',
      (WidgetTester tester) async {
        final repo = _CompleterDashboardRepository();

        await tester.pumpWidget(_buildHomeScreen(repository: repo));
        await tester.pump();

        // Skeleton should be visible while waiting for data
        expect(find.byType(DashboardSkeleton), findsOneWidget);
        expect(find.byType(BalanceCard), findsNothing);

        // Complete async request
        final mockData = await MockDashboardRepository(
          latency: Duration.zero,
        ).getDashboardSummary(groupId: 'g1');
        repo.completer.complete(mockData);

        await tester.pumpAndSettle();

        // Skeleton replaced by real content
        expect(find.byType(DashboardSkeleton), findsNothing);
        expect(find.byType(BalanceCard), findsOneWidget);
      },
    );

    testWidgets('renders all key metrics, amounts, and member payment statuses', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _buildHomeScreen(
          repository: MockDashboardRepository(latency: Duration.zero),
          clock: () => DateTime(2026, 11, 2),
          surfaceSize: const Size(390, 2200),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Group name in AppBar
      expect(find.text('Himalayan Crew'), findsOneWidget);

      // 2. Verified balance & pending amount
      expect(find.text('Verified balance'), findsOneWidget);
      expect(find.text('NPR 7,300'), findsOneWidget);
      expect(find.text('Pending verification: NPR 700'), findsOneWidget);
      expect(find.text('Not included in balance'), findsOneWidget);

      // 3. Contribution progress card
      expect(find.text('November 2026 contributions'), findsOneWidget);
      expect(find.text('NPR 2,100 of NPR 2,800'), findsOneWidget);
      expect(find.text('3 of 4 members verified'), findsOneWidget);
      expect(find.text('NPR 700 to go'), findsOneWidget);

      // 4. Member payment status list
      expect(find.text('Payment status'), findsOneWidget);
      expect(find.text('Nirvan (you)'), findsOneWidget);
      expect(find.text('Sita'), findsOneWidget);
      expect(find.text('Ram'), findsOneWidget);
      expect(find.text('Hari'), findsOneWidget);

      // 5. Upcoming deadlines card
      expect(find.text('Upcoming deadlines'), findsOneWidget);
      expect(find.text('November contributions'), findsOneWidget);
      expect(find.text('1 outstanding'), findsOneWidget);

      // 6. Recent activity card with Hari's pending contribution
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RecentActivityCard),
          matching: find.text("Hari's contribution"),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(RecentActivityCard),
          matching: find.text('Pending verification'),
        ),
        findsOneWidget,
      );

      // Pending item in recent activity does NOT affect verified balance (still NPR 7,300)
      expect(find.text('NPR 7,300'), findsAtLeastNWidgets(1));

      // 7. Savings growth chart
      expect(find.text('Savings growth'), findsOneWidget);
      expect(find.byType(SavingsGrowthChart), findsOneWidget);
      final chartWidget = tester.widget<SavingsGrowthChart>(
        find.byType(SavingsGrowthChart),
      );
      // The chart's last point equals the verified balance (NPR 7,300)
      expect(
        chartWidget.points.last.verifiedBalanceAtMonthEnd,
        equals(Money.rupees(7300)),
      );
      expect(
        chartWidget.points.last.verifiedBalanceAtMonthEnd.formatted,
        equals('NPR 7,300'),
      );

      // 8. All 6 sections present and arranged in order
      expect(find.byType(BalanceCard), findsOneWidget);
      expect(find.byType(SavingsGrowthChart), findsOneWidget);
      expect(find.byType(ContributionProgressCard), findsOneWidget);
      expect(find.byType(MemberPaymentStatusList), findsOneWidget);
      expect(find.byType(UpcomingDeadlinesCard), findsOneWidget);
      expect(find.byType(RecentActivityCard), findsOneWidget);

      final balanceDy = tester.getTopLeft(find.byType(BalanceCard)).dy;
      final chartDy = tester.getTopLeft(find.byType(SavingsGrowthChart)).dy;
      final progressDy = tester
          .getTopLeft(find.byType(ContributionProgressCard))
          .dy;
      final membersDy = tester
          .getTopLeft(find.byType(MemberPaymentStatusList))
          .dy;
      final deadlinesDy = tester
          .getTopLeft(find.byType(UpcomingDeadlinesCard))
          .dy;
      final activityDy = tester.getTopLeft(find.byType(RecentActivityCard)).dy;

      expect(balanceDy < chartDy, isTrue);
      expect(chartDy < progressDy, isTrue);
      expect(progressDy < membersDy, isTrue);
      expect(membersDy < deadlinesDy, isTrue);
      expect(deadlinesDy < activityDy, isTrue);
    });

    testWidgets(
      'Repository throws on first call -> shows AppErrorState with friendly message -> tap "Try again" -> second call succeeds with data',
      (WidgetTester tester) async {
        final flakyRepo = _FlakyDashboardRepository();

        // Uses REAL dashboardSummaryProvider with overridden dashboardRepositoryProvider
        await tester.pumpWidget(
          _buildHomeScreen(
            repository: flakyRepo,
            clock: () => DateTime(2026, 11, 2),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Error state displayed
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('Something went wrong'), findsOneWidget);
        // Friendly message is shown
        expect(
          find.text(
            "We couldn't load your group's data. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        // Raw exception text is NOT shown
        expect(
          find.textContaining('Network connection timed out'),
          findsNothing,
        );
        expect(find.textContaining('Exception'), findsNothing);
        expect(find.text('Try again'), findsOneWidget);

        // 2. Tap "Try again" to retry
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();

        // 3. Second call succeeds, error state gone, dashboard data displayed
        expect(find.byType(AppErrorState), findsNothing);
        expect(find.text('Verified balance'), findsOneWidget);
        expect(find.text('NPR 7,300'), findsOneWidget);
      },
    );

    group('Relative due date formatting', () {
      testWidgets('formats "Due in 3 days" for 2026-11-02', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _buildHomeScreen(
            repository: MockDashboardRepository(latency: Duration.zero),
            clock: () => DateTime(2026, 11, 2),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Due in 3 days'), findsOneWidget);
      });

      testWidgets('formats "Due today" for 2026-11-05', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _buildHomeScreen(
            repository: MockDashboardRepository(latency: Duration.zero),
            clock: () => DateTime(2026, 11, 5),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Due today'), findsOneWidget);
      });

      testWidgets('formats "2 days overdue" for 2026-11-07', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _buildHomeScreen(
            repository: MockDashboardRepository(latency: Duration.zero),
            clock: () => DateTime(2026, 11, 7),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('2 days overdue'), findsOneWidget);
      });
    });

    group('Scale Safety', () {
      testWidgets(
        'renders without layout overflow on narrow screen (360x640) with 1.3 font scale',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildHomeScreen(
              repository: MockDashboardRepository(latency: Duration.zero),
              clock: () => DateTime(2026, 11, 2),
              textScaleFactor: 1.3,
              surfaceSize: const Size(360, 640),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Verified balance'), findsOneWidget);
          expect(find.text('NPR 7,300'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'renders without layout overflow on narrow screen (360x640) with 2.0 font scale',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildHomeScreen(
              repository: MockDashboardRepository(latency: Duration.zero),
              clock: () => DateTime(2026, 11, 2),
              textScaleFactor: 2.0,
              surfaceSize: const Size(360, 640),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Verified balance'), findsOneWidget);
          expect(find.text('NPR 7,300'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    });

    testWidgets('pull to refresh triggers data reload after data is shown', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _buildHomeScreen(
          repository: MockDashboardRepository(latency: Duration.zero),
          clock: () => DateTime(2026, 11, 2),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verified balance'), findsOneWidget);

      // Trigger pull to refresh gesture
      await tester.fling(find.byType(HomeScreen), const Offset(0, 300), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Verified balance'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'shows friendly error state when GroupAccessException is thrown',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildHomeScreen(
            authOverrides: testAuthOverrides(restoredUser: kTestUserNoGroup),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsOneWidget);
        expect(
          find.text(
            "We couldn't load your group's data. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('GroupAccessException'), findsNothing);
      },
    );
  });
}
