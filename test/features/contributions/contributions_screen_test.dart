import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/domain/entities/contribution_period.dart';
import 'package:broke_travelers/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/contributions/presentation/screens/contributions_screen.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/shared/widgets/app_status_chip.dart';

import '../../helpers/test_app.dart';

const _loadError =
    "We couldn't load contributions. Check your connection and try again.";
const _owner = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);

class _FlakyContributionsRepository implements ContributionsRepository {
  final MockContributionsRepository delegate = MockContributionsRepository(
    latency: Duration.zero,
  );
  int periodsCallCount = 0;

  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async {
    periodsCallCount++;
    if (periodsCallCount == 1) {
      throw Exception('sensitive backend details');
    }
    return delegate.getPeriods(groupId: groupId);
  }

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) => delegate.getPeriod(groupId: groupId, periodId: periodId);
}

class _GroupAccessFailureRepository implements ContributionsRepository {
  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async => throw const GroupAccessException();

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async => throw const GroupAccessException();
}

Widget _buildApp({ContributionsRepository? repository}) => ProviderScope(
  overrides: [
    ...testAuthOverrides(),
    dashboardRepositoryProvider.overrideWithValue(
      MockDashboardRepository(latency: Duration.zero),
    ),
    clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
    paymentsRepositoryProvider.overrideWith((ref) {
      final store = ref.watch(mockGroupStoreProvider);
      return MockPaymentsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => _owner,
        now: () => DateTime(2026, 11, 6),
      );
    }),
    if (repository != null)
      contributionsRepositoryProvider.overrideWithValue(repository),
  ],
  child: const BrokeTravelersApp(),
);

Widget _buildOverflowScreen({
  required ThemeMode themeMode,
  required Size size,
}) => ProviderScope(
  overrides: [
    ...testAuthOverrides(),
    dashboardRepositoryProvider.overrideWithValue(
      MockDashboardRepository(latency: Duration.zero),
    ),
    clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
    paymentsRepositoryProvider.overrideWith((ref) {
      final store = ref.watch(mockGroupStoreProvider);
      return MockPaymentsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => _owner,
        now: () => DateTime(2026, 11, 6),
      );
    }),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: themeMode,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(size: size, textScaler: const TextScaler.linear(2)),
        child: const ContributionsScreen(),
      ),
    ),
  ),
);

Future<void> _openContributions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('November 2026 contributions'),
    250,
  );
  await tester.tap(find.text('November 2026 contributions'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('lists periods newest first with current status and viewer total', (
    tester,
  ) async {
    await tester.pumpWidget(_buildApp());
    await tester.pumpAndSettle();
    await _openContributions(tester);

    expect(find.text('Contributions'), findsOneWidget);
    expect(find.text('Your contributions'), findsOneWidget);
    expect(find.text('NPR 2,100 verified'), findsOneWidget);
    expect(find.text('September 2026'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Due 5 Nov 2026'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppStatusChip),
        matching: find.text('Pending verification'),
      ),
      findsOneWidget,
    );
    expect(find.text('3 of 4 members verified'), findsOneWidget);
    expect(find.text('NPR 2,100 received of NPR 2,800'), findsOneWidget);
    expect(find.text('Current'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'November 2026, Pending verification, 3 of 4 members verified, NPR 2,100 received of NPR 2,800',
      ),
      findsOneWidget,
    );

    final currentIndex = tester.getTopLeft(find.text('November 2026')).dy;
    final octoberIndex = tester.getTopLeft(find.text('October 2026')).dy;
    final septemberIndex = tester.getTopLeft(find.text('September 2026')).dy;
    expect(currentIndex, lessThan(octoberIndex));
    expect(octoberIndex, lessThan(septemberIndex));

    await tester.tap(find.text('November 2026'));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.text('November 2026')));
    expect(router.canPop(), isTrue);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Your contributions'), findsOneWidget);
  });

  testWidgets(
    'fixed error message retries through the real repository provider',
    (tester) async {
      final repository = _FlakyContributionsRepository();
      await tester.pumpWidget(_buildApp(repository: repository));
      await tester.pumpAndSettle();
      await _openContributions(tester);

      expect(find.text(_loadError), findsOneWidget);
      expect(find.text('sensitive backend details'), findsNothing);
      expect(repository.periodsCallCount, 1);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(repository.periodsCallCount, 2);
      expect(find.text(_loadError), findsNothing);
      expect(find.text('November 2026'), findsOneWidget);
    },
  );

  testWidgets('GroupAccessException shows the fixed contributions error', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildApp(repository: _GroupAccessFailureRepository()),
    );
    await tester.pumpAndSettle();
    await _openContributions(tester);

    expect(find.text(_loadError), findsOneWidget);
    expect(find.text('GroupAccessException'), findsNothing);
  });

  testWidgets('pull to refresh reloads contribution periods', (tester) async {
    final repository = _FlakyContributionsRepository()..periodsCallCount = 1;
    await tester.pumpWidget(_buildApp(repository: repository));
    await tester.pumpAndSettle();
    await _openContributions(tester);
    expect(find.text('November 2026'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 500));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(repository.periodsCallCount, greaterThan(1));
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('does not overflow at compact sizes, scale 2, in either theme', (
    tester,
  ) async {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      for (final size in [const Size(360, 640), const Size(320, 568)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          _buildOverflowScreen(themeMode: themeMode, size: size),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
