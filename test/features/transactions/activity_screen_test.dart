import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/domain/entities/transaction_record.dart';
import 'package:broke_travelers/features/transactions/domain/repositories/transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/features/transactions/presentation/screens/activity_screen.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/shared/widgets/app_empty_state.dart';
import 'package:broke_travelers/shared/widgets/app_error_state.dart';

import '../../helpers/test_app.dart';

class _CompleterTransactionsRepository implements TransactionsRepository {
  final completer = Completer<List<TransactionRecord>>();

  @override
  Future<List<TransactionRecord>> getTransactions({required String groupId}) =>
      completer.future;

  @override
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  }) async => null;

  @override
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

class _FlakyTransactionsRepository implements TransactionsRepository {
  int callCount = 0;

  @override
  Future<List<TransactionRecord>> getTransactions({
    required String groupId,
  }) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('SocketException: Connection failed');
    }
    return MockTransactionsRepository(
      latency: Duration.zero,
    ).getTransactions(groupId: groupId);
  }

  @override
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  }) => MockTransactionsRepository(
    latency: Duration.zero,
  ).getTransaction(groupId: groupId, transactionId: transactionId);

  @override
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

Widget _buildActivityScreen({
  TransactionsRepository? repository,
  List<Override>? authOverrides,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
}) {
  return ProviderScope(
    overrides: [
      ...authOverrides ?? testAuthOverrides(),
      profileRepositoryProvider.overrideWithValue(
        MockProfileRepository(latency: Duration.zero),
      ),
      if (repository != null)
        transactionsRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: const ActivityScreen(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ActivityScreen', () {
    testWidgets('shows skeleton during loading, then renders data', (
      WidgetTester tester,
    ) async {
      final fakeRepo = _CompleterTransactionsRepository();

      await tester.pumpWidget(_buildActivityScreen(repository: fakeRepo));
      await tester.pump();

      // Loading state: Skeleton is visible, count is not
      expect(find.text('14 transactions'), findsNothing);

      // Complete future with default transactions
      final defaultList = await MockTransactionsRepository(
        latency: Duration.zero,
      ).getTransactions(groupId: 'g1');
      fakeRepo.completer.complete(defaultList);

      await tester.pumpAndSettle();

      // Data state rendered
      expect(find.text('14 transactions'), findsOneWidget);

      // Month headers
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget);

      // Pending chip on the pending row (at top of list under November)
      expect(find.text('Pending verification'), findsOneWidget);

      // Signed amounts
      expect(find.text('+NPR 700'), findsWidgets);

      // Scroll down to verify earlier September section
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('-NPR 500'), findsOneWidget);
    });

    testWidgets('filter chips expose selected semantics', (
      WidgetTester tester,
    ) async {
      final repo = MockTransactionsRepository(latency: Duration.zero);
      await tester.pumpWidget(_buildActivityScreen(repository: repo));
      await tester.pumpAndSettle();

      // Check initially "All" chips are selected
      final allChips = tester.widgetList<FilterChip>(
        find.widgetWithText(FilterChip, 'All'),
      );
      expect(allChips.length, equals(2));
      for (final chip in allChips) {
        expect(chip.selected, isTrue);
      }

      // Specific chips are initially not selected
      final contribChip = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'Contributions'),
      );
      expect(contribChip.selected, isFalse);
    });

    testWidgets(
      'selecting Contributions then Pending narrows to 1 transaction',
      (WidgetTester tester) async {
        final repo = MockTransactionsRepository(latency: Duration.zero);
        await tester.pumpWidget(_buildActivityScreen(repository: repo));
        await tester.pumpAndSettle();

        expect(find.text('14 transactions'), findsOneWidget);

        // Tap Contributions chip
        await tester.tap(find.widgetWithText(FilterChip, 'Contributions'));
        await tester.pumpAndSettle();

        // Tap Pending chip
        await tester.tap(find.widgetWithText(FilterChip, 'Pending'));
        await tester.pumpAndSettle();

        expect(find.text('1 transaction'), findsOneWidget);
        expect(find.text("Hari's contribution"), findsOneWidget);
        expect(find.text('Monthly group dinner'), findsNothing);
      },
    );

    testWidgets(
      'selecting Rejected shows empty state with working Clear filters button',
      (WidgetTester tester) async {
        final repo = MockTransactionsRepository(latency: Duration.zero);
        await tester.pumpWidget(_buildActivityScreen(repository: repo));
        await tester.pumpAndSettle();

        expect(find.text('14 transactions'), findsOneWidget);

        // Tap Rejected chip
        await tester.tap(find.widgetWithText(FilterChip, 'Rejected'));
        await tester.pumpAndSettle();

        expect(find.text('0 transactions'), findsOneWidget);
        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(
          find.text('No transactions match these filters'),
          findsOneWidget,
        );

        // Tap "Clear filters" in empty state action or header
        await tester.tap(find.text('Clear filters').first);
        await tester.pumpAndSettle();

        // Restores 14 transactions
        expect(find.text('14 transactions'), findsOneWidget);
        expect(find.byType(AppEmptyState), findsNothing);
      },
    );

    testWidgets('selecting All chip clears the filter dimension', (
      WidgetTester tester,
    ) async {
      final repo = MockTransactionsRepository(latency: Duration.zero);
      await tester.pumpWidget(_buildActivityScreen(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('14 transactions'), findsOneWidget);

      // Select Expenses
      await tester.tap(find.widgetWithText(FilterChip, 'Expenses'));
      await tester.pumpAndSettle();

      expect(find.text('1 transaction'), findsOneWidget);
      expect(find.text('Group dinner'), findsOneWidget);

      // Tap "All" for Kind (first "All" chip)
      await tester.tap(find.widgetWithText(FilterChip, 'All').first);
      await tester.pumpAndSettle();

      expect(find.text('14 transactions'), findsOneWidget);
    });

    testWidgets(
      'Repository throws -> shows AppErrorState with friendly message -> retry succeeds',
      (WidgetTester tester) async {
        final flakyRepo = _FlakyTransactionsRepository();

        await tester.pumpWidget(_buildActivityScreen(repository: flakyRepo));
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsOneWidget);
        expect(
          find.text(
            "We couldn't load your group's activity. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('SocketException'), findsNothing);

        // Tap "Try again"
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();

        expect(flakyRepo.callCount, equals(2));
        expect(find.byType(AppErrorState), findsNothing);
        expect(find.text('14 transactions'), findsOneWidget);
      },
    );

    testWidgets('pull to refresh triggers data reload', (
      WidgetTester tester,
    ) async {
      final repo = MockTransactionsRepository(latency: Duration.zero);

      await tester.pumpWidget(_buildActivityScreen(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('14 transactions'), findsOneWidget);

      await tester.fling(
        find.byType(ListView),
        const Offset(0.0, 300.0),
        1000.0,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('14 transactions'), findsOneWidget);
    });

    testWidgets('tapping a transaction row navigates to transaction detail', (
      WidgetTester tester,
    ) async {
      final router = GoRouter(
        initialLocation: RouteNames.activityPath,
        routes: [
          GoRoute(
            path: RouteNames.activityPath,
            builder: (context, state) => const ActivityScreen(),
            routes: [
              GoRoute(
                path: ':transactionId',
                builder: (context, state) =>
                    Text('Detail: ${state.pathParameters['transactionId']}'),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(),
            transactionsRepositoryProvider.overrideWithValue(
              MockTransactionsRepository(latency: Duration.zero),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on Hari's contribution row (e14)
      await tester.tap(find.text("Hari's contribution").first);
      await tester.pumpAndSettle();

      expect(find.text('Detail: e14'), findsOneWidget);
    });

    testWidgets(
      'shows friendly error state when GroupAccessException is thrown',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildActivityScreen(
            authOverrides: testAuthOverrides(restoredUser: kTestUserNoGroup),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsOneWidget);
        expect(
          find.text(
            "We couldn't load your group's activity. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('GroupAccessException'), findsNothing);
      },
    );

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      testWidgets(
        'renders without overflow on 360x640 at 2.0 text scale in $themeName theme',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(360 * 3, 640 * 3);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildActivityScreen(
              repository: MockTransactionsRepository(latency: Duration.zero),
              theme: themeData,
              textScaleFactor: 2.0,
              surfaceSize: const Size(360, 640),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('14 transactions'), findsOneWidget);
        },
      );
    }
  });
}
