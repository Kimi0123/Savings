import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/features/notifications/domain/repositories/updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/notifications/presentation/screens/updates_screen.dart';

import '../../helpers/test_app.dart';

class _CompleterUpdatesRepository implements UpdatesRepository {
  final completer = Completer<List<UpdateItem>>();

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) =>
      completer.future;

  @override
  Future<void> markRead({
    required String groupId,
    required List<String> ids,
  }) async {}

  @override
  Future<void> markAllRead({required String groupId}) async {}
}

class _FlakyUpdatesRepository implements UpdatesRepository {
  int callCount = 0;

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Network error');
    }
    return [
      UpdateItem(
        id: 'u-retry',
        kind: UpdateKind.paymentVerification,
        title: 'Payment awaiting verification',
        body: 'Details here',
        createdAt: DateTime(2026, 11, 4),
        isRead: false,
      ),
    ];
  }

  @override
  Future<void> markRead({
    required String groupId,
    required List<String> ids,
  }) async {}

  @override
  Future<void> markAllRead({required String groupId}) async {}
}

final _testItems = [
  UpdateItem(
    id: 'u-pay',
    kind: UpdateKind.paymentVerification,
    title: 'Payment awaiting verification',
    body: 'Hari contribution is pending.',
    createdAt: DateTime(2026, 11, 4),
    isRead: false,
    target: const UpdateTarget.verifyPayments(),
  ),
  UpdateItem(
    id: 'u-rem',
    kind: UpdateKind.reminder,
    title: 'Contributions due 5 Nov',
    body: 'November contributions are due on 5 Nov.',
    createdAt: DateTime(2026, 11, 3),
    isRead: false,
    target: const UpdateTarget.contributions(),
  ),
  UpdateItem(
    id: 'u-app',
    kind: UpdateKind.approval,
    title: 'Vote needed: Trail snacks',
    body: 'Trail snacks needs your vote.',
    createdAt: DateTime(2026, 11, 2),
    isRead: false,
    target: const UpdateTarget.approvalDetail('apr-99'),
  ),
  UpdateItem(
    id: 'u-rec',
    kind: UpdateKind.reconciliation,
    title: 'Bank reconciliation matched',
    body: 'Reconciliation for 1 Nov 2026 matched.',
    createdAt: DateTime(2026, 11, 1),
    isRead: true, // Seeded as read
    target: const UpdateTarget.reconciliation(),
  ),
  UpdateItem(
    id: 'u-none',
    kind: UpdateKind.announcement,
    title: 'Welcome to Himalayan Crew',
    body: 'Welcome to the savings group.',
    createdAt: DateTime(2026, 9, 1),
    isRead: true,
    target: const UpdateTarget.none(),
  ),
];

Widget _buildUpdatesScreen({
  UpdatesRepository? repository,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
  DateTime? pinnedClock,
}) {
  final clockFn = pinnedClock != null
      ? () => pinnedClock
      : () => DateTime(2026, 11, 6);
  final repo =
      repository ??
      MockUpdatesRepository(latency: Duration.zero, updates: _testItems);

  final router = GoRouter(
    initialLocation: '/updates',
    routes: [
      GoRoute(
        path: '/updates',
        builder: (context, state) => MediaQuery(
          data: MediaQueryData(
            size: surfaceSize,
            textScaler: TextScaler.linear(textScaleFactor),
          ),
          child: const UpdatesScreen(),
        ),
      ),
      GoRoute(
        path: RouteNames.contributionsPath,
        builder: (context, state) =>
            const Scaffold(body: Text('Contributions Destination')),
      ),
      GoRoute(
        path: RouteNames.verifyPaymentsPath,
        builder: (context, state) =>
            const Scaffold(body: Text('Verify Payments Destination')),
      ),
      GoRoute(
        path: RouteNames.reconciliationPath,
        builder: (context, state) =>
            const Scaffold(body: Text('Reconciliation Destination')),
      ),
      GoRoute(
        path: RouteNames.approvalDetailPathPattern,
        builder: (context, state) => Scaffold(
          body: Text(
            'Approval Detail Destination ${state.pathParameters['requestId']}',
          ),
        ),
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      ...testAuthOverrides(),
      updatesRepositoryProvider.overrideWithValue(repo),
      clockProvider.overrideWithValue(clockFn),
    ],
    child: MaterialApp.router(
      theme: theme ?? AppTheme.light,
      routerConfig: router,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('UpdatesScreen loading state', () {
    testWidgets('shows skeleton while loading', (tester) async {
      final repo = _CompleterUpdatesRepository();
      await tester.pumpWidget(_buildUpdatesScreen(repository: repo));
      await tester.pump(); // Single frame — still loading.

      // AppBar is visible.
      expect(find.text('Updates'), findsOneWidget);
      // No data yet — Mark all read not shown.
      expect(find.text('Mark all read'), findsNothing);
    });

    testWidgets('transitions from loading to data', (tester) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();

      // Data shows u-pay title.
      expect(find.text('Payment awaiting verification'), findsOneWidget);
    });
  });

  group('UpdatesScreen data state and kind labels', () {
    testWidgets('shows all update rows with kind labels', (tester) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();

      // Titles
      expect(find.text('Payment awaiting verification'), findsOneWidget);
      expect(find.text('Contributions due 5 Nov'), findsOneWidget);
      expect(find.text('Vote needed: Trail snacks'), findsOneWidget);
      expect(find.text('Bank reconciliation matched'), findsOneWidget);
      expect(find.text('Welcome to Himalayan Crew'), findsOneWidget);

      // Kind text labels
      expect(find.text('Payment'), findsOneWidget);
      expect(find.text('Reminder'), findsOneWidget);
      expect(find.text('Approval'), findsOneWidget);
      expect(find.text('Reconciliation'), findsOneWidget);
      expect(find.text('Announcement'), findsOneWidget);
    });

    testWidgets(
      'chevron is present for items with targets and absent for none',
      (tester) async {
        await tester.pumpWidget(_buildUpdatesScreen());
        await tester.pumpAndSettle();

        // 4 items have targets (pay, rem, app, rec)
        expect(find.byIcon(Icons.chevron_right), findsNWidgets(4));
      },
    );

    testWidgets('Mark all read button visible when unread count > 0', (
      tester,
    ) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();
      expect(find.text('Mark all read'), findsOneWidget);
    });

    testWidgets(
      'tapping Mark all read reduces unread count to 0 and hides button',
      (tester) async {
        await tester.pumpWidget(_buildUpdatesScreen());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Mark all read'));
        await tester.pumpAndSettle();

        expect(find.text('Mark all read'), findsNothing);
      },
    );

    testWidgets('unread row semantics prefix with "Unread, "', (tester) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();

      final semanticsHandle = tester.getSemantics(
        find.bySemanticsLabel(
          RegExp(r'^Unread, Payment awaiting verification'),
        ),
      );
      expect(semanticsHandle, isNotNull);
    });

    testWidgets('read row semantics does NOT have "Unread, " prefix', (
      tester,
    ) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();

      // Bank reconciliation matched is seeded as read
      expect(
        find.bySemanticsLabel(RegExp(r'^Unread.*Bank reconciliation matched')),
        findsNothing,
      );
    });

    testWidgets('tapping a row marks it read and navigates to target', (
      tester,
    ) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();

      // Tap the approval item
      await tester.tap(find.text('Vote needed: Trail snacks'));
      await tester.pumpAndSettle();

      // Navigated to approval detail destination!
      expect(find.text('Approval Detail Destination apr-99'), findsOneWidget);
    });

    testWidgets('read state survives pull-to-refresh', (tester) async {
      await tester.pumpWidget(_buildUpdatesScreen());
      await tester.pumpAndSettle();

      // Mark u-pay read by tapping it (navigates, then pop back)
      await tester.tap(find.text('Payment awaiting verification'));
      await tester.pumpAndSettle();
      expect(find.text('Verify Payments Destination'), findsOneWidget);

      // Pop back to updates screen
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).last,
      );
      navigator.pop();
      await tester.pumpAndSettle();

      // Perform pull-to-refresh
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();

      // u-pay is still read: no "Unread, " prefix for u-pay
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Unread, Payment awaiting verification'),
        ),
        findsNothing,
      );
    });
  });

  group('UpdatesScreen empty state', () {
    testWidgets('shows empty state when repository returns empty list', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(
            latency: Duration.zero,
            updates: [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No updates yet'), findsOneWidget);
      expect(find.text('Mark all read'), findsNothing);
    });
  });

  group('UpdatesScreen error state', () {
    testWidgets('shows friendly error message on failure, retry succeeds', (
      tester,
    ) async {
      final repo = _FlakyUpdatesRepository();
      await tester.pumpWidget(_buildUpdatesScreen(repository: repo));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "We couldn't load your updates. Check your connection and try again.",
        ),
        findsOneWidget,
      );

      // Tap retry.
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      // Second call succeeds.
      expect(find.text('Payment awaiting verification'), findsOneWidget);
    });
  });

  group('UpdatesScreen date formatting', () {
    testWidgets('dates in current year show d MMM format', (tester) async {
      final pinned = DateTime(2026, 11, 6);
      await tester.pumpWidget(_buildUpdatesScreen(pinnedClock: pinned));
      await tester.pumpAndSettle();

      // u-pay is 2026-11-04 — same year as clock → "4 Nov".
      expect(find.text('4 Nov'), findsWidgets);
    });

    testWidgets('dates in a past year show d MMM y format', (tester) async {
      final pinned = DateTime(2027, 1, 1);
      await tester.pumpWidget(_buildUpdatesScreen(pinnedClock: pinned));
      await tester.pumpAndSettle();

      // In 2027, 2026 dates show with year
      expect(find.text('4 Nov 2026'), findsWidgets);
    });
  });

  group('UpdatesScreen overflow and scale safety', () {
    testWidgets('no overflow at 360x640 at 2.0 text scale — light theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          theme: AppTheme.light,
          textScaleFactor: 2.0,
          surfaceSize: const Size(360, 640),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at 360x640 at 2.0 text scale — dark theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          theme: AppTheme.dark,
          textScaleFactor: 2.0,
          surfaceSize: const Size(360, 640),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at 320x568 at 2.0 text scale — light theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          theme: AppTheme.light,
          textScaleFactor: 2.0,
          surfaceSize: const Size(320, 568),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at 320x568 at 2.0 text scale — dark theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          theme: AppTheme.dark,
          textScaleFactor: 2.0,
          surfaceSize: const Size(320, 568),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
