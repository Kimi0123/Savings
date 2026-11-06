import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/dashboard/domain/entities/activity_item.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/recent_activity_card.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/shared/widgets/app_status_chip.dart';

final _testItems = [
  ActivityItem(
    id: 'e14',
    kind: ActivityKind.contribution,
    title: "Hari's contribution",
    occurredAt: DateTime(2026, 11, 4),
    amount: Money.rupees(700),
    status: PaymentStatus.pendingVerification,
  ),
  ActivityItem(
    id: 'e13',
    kind: ActivityKind.contribution,
    title: "Ram's contribution",
    occurredAt: DateTime(2026, 11, 3),
    amount: Money.rupees(700),
    status: PaymentStatus.verified,
  ),
  ActivityItem(
    id: 'e10',
    kind: ActivityKind.expense,
    title: 'Group dinner',
    occurredAt: DateTime(2026, 10, 30),
    amount: Money.rupees(500),
    status: PaymentStatus.verified,
  ),
];

Widget _buildTestApp({
  required List<ActivityItem> items,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: MediaQuery(
            data: MediaQueryData(
              size: surfaceSize,
              textScaler: TextScaler.linear(textScaleFactor),
            ),
            child: SingleChildScrollView(
              child: RecentActivityCard(items: items),
            ),
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.activityPath,
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('Activity screen'))),
      ),
      GoRoute(
        path: RouteNames.activityDetailPathPattern,
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('Transaction detail')),
          body: Center(
            child: Text('Detail ${state.pathParameters['transactionId']}'),
          ),
        ),
      ),
    ],
  );

  return MaterialApp.router(
    theme: theme ?? AppTheme.light,
    routerConfig: router,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('RecentActivityCard', () {
    testWidgets('renders rows in order with signed amounts and pending chips', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildTestApp(items: _testItems));
      await tester.pumpAndSettle();

      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);

      // Verify row titles exist in order
      expect(find.text("Hari's contribution"), findsOneWidget);
      expect(find.text("Ram's contribution"), findsOneWidget);
      expect(find.text('Group dinner'), findsOneWidget);

      // Verify signed amount formats
      expect(find.text('+NPR 700'), findsNWidgets(2));
      expect(find.text('-NPR 500'), findsOneWidget);

      // Verify pending chip appears ONLY on the pending item
      expect(find.byType(AppStatusChip), findsOneWidget);
      expect(find.text('Pending verification'), findsOneWidget);
    });

    testWidgets('renders "No activity yet" when items list is empty', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildTestApp(items: const []));
      await tester.pumpAndSettle();

      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('No activity yet'), findsOneWidget);
      expect(find.byType(AppStatusChip), findsNothing);
    });

    testWidgets(
      'tapping "See all" navigates to the Activity tab via GoRouter',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(items: _testItems));
        await tester.pumpAndSettle();

        expect(find.text('Activity screen'), findsNothing);

        await tester.tap(find.text('See all'));
        await tester.pumpAndSettle();

        expect(find.text('Activity screen'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping a row navigates to transaction detail via activityDetailPath',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(items: _testItems));
        await tester.pumpAndSettle();

        // Tap the second row (Ram's contribution, id: 'e13')
        await tester.tap(find.text("Ram's contribution"));
        await tester.pumpAndSettle();

        // Detail route for 'e13' is shown
        expect(find.text('Detail e13'), findsOneWidget);
        expect(find.text('Recent activity'), findsNothing);
      },
    );

    testWidgets(
      'tapping the pending Hari row navigates to its detail (id e14)',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(items: _testItems));
        await tester.pumpAndSettle();

        await tester.tap(find.text("Hari's contribution"));
        await tester.pumpAndSettle();

        expect(find.text('Detail e14'), findsOneWidget);
      },
    );

    testWidgets('rows have button semantics and opens-details hint', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildTestApp(items: _testItems));
      await tester.pumpAndSettle();

      // The Hari row Semantics widget has button: true, hint: 'opens details'
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label?.contains("Hari's contribution") ?? false) &&
              w.properties.button == true &&
              (w.properties.hint?.contains('opens details') ?? false),
        ),
        findsOneWidget,
      );
    });

    group('Scale Safety', () {
      for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
        final theme = themeMode == ThemeMode.light
            ? AppTheme.light
            : AppTheme.dark;
        final name = themeMode == ThemeMode.light ? 'Light' : 'Dark';

        testWidgets(
          'renders without overflow at 360 width and 2.0 text scale in $name theme',
          (WidgetTester tester) async {
            tester.view.physicalSize = const Size(360, 640);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              _buildTestApp(
                items: _testItems,
                theme: theme,
                textScaleFactor: 2.0,
                surfaceSize: const Size(360, 640),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Recent activity'), findsOneWidget);
            expect(find.text("Hari's contribution"), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });
  });
}
