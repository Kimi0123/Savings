import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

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
}

class _FlakyUpdatesRepository implements UpdatesRepository {
  int callCount = 0;

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Network error');
    }
    return MockUpdatesRepository(
      latency: Duration.zero,
    ).getUpdates(groupId: groupId);
  }
}

Widget _buildUpdatesScreen({
  UpdatesRepository? repository,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
  DateTime? pinnedClock,
}) {
  // Pin clock to 2026-11-06 for year-comparison date tests.
  final clockFn = pinnedClock != null ? () => pinnedClock : DateTime.now;
  return ProviderScope(
    overrides: [
      ...testAuthOverrides(),
      if (repository != null)
        updatesRepositoryProvider.overrideWithValue(repository),
      clockProvider.overrideWithValue(clockFn),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: const UpdatesScreen(),
      ),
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
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // Data shows u1 title.
      expect(find.text('Payment awaiting verification'), findsOneWidget);
    });
  });

  group('UpdatesScreen data state', () {
    testWidgets('shows 5 update rows', (tester) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // All 5 titles should be present.
      expect(find.text('Payment awaiting verification'), findsOneWidget);
      expect(find.text('Contributions due 5 Nov'), findsOneWidget);
      expect(find.text('Group dinner recorded'), findsOneWidget);
      expect(find.text('Interest credited'), findsOneWidget);
      expect(find.text('Welcome to Himalayan Crew'), findsOneWidget);
    });

    testWidgets('Mark all read button visible when unread count > 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mark all read'), findsOneWidget);
    });

    testWidgets('tapping a row marks it read and lowers unread count', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // u1 row is unread; tap it.
      await tester.tap(find.text('Payment awaiting verification'));
      await tester.pumpAndSettle();

      // Only u2 remains unread; button still visible.
      expect(find.text('Mark all read'), findsOneWidget);
    });

    testWidgets('Mark all read button hides when count reaches 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();

      expect(find.text('Mark all read'), findsNothing);
    });

    testWidgets('unread row semantics prefix with "Unread, "', (tester) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // Find semantics node that starts with "Unread, Payment".
      final semanticsHandle = tester.getSemantics(
        find.bySemanticsLabel(RegExp(r'^Unread, Payment')),
      );
      expect(semanticsHandle, isNotNull);
    });

    testWidgets('read row semantics does NOT have "Unread, " prefix', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // u3 (Group dinner) is seeded as read — its semantics must not contain "Unread".
      expect(
        find.bySemanticsLabel(RegExp(r'^Unread.*Group dinner')),
        findsNothing,
      );
    });

    testWidgets('read state survives pull-to-refresh', (tester) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // Mark u1 read.
      await tester.tap(find.text('Payment awaiting verification'));
      await tester.pumpAndSettle();

      // Perform pull-to-refresh.
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();

      // Count is still 1 (only u2 unread).
      expect(find.text('Mark all read'), findsOneWidget);
      // u1 no longer has "Unread" semantics prefix.
      expect(
        find.bySemanticsLabel(RegExp(r'^Unread.*Payment awaiting')),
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
          surfaceSize: const Size(390, 844),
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
      // Pin clock to 2026-11-06.
      final pinned = DateTime(2026, 11, 6);
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
          pinnedClock: pinned,
        ),
      );
      await tester.pumpAndSettle();

      // u1 is 2026-11-04 — same year as clock → "4 Nov".
      expect(find.text('4 Nov'), findsWidgets);
    });

    testWidgets('dates in a past year show d MMM y format', (tester) async {
      // Pin clock to 2027-01-01 — all mock items are in 2026.
      final pinned = DateTime(2027, 1, 1);
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
          pinnedClock: pinned,
        ),
      );
      await tester.pumpAndSettle();

      // u1 is 2026-11-04 — previous year → "4 Nov 2026".
      expect(find.text('4 Nov 2026'), findsWidgets);
    });
  });

  group('UpdatesScreen overflow', () {
    testWidgets('no overflow at 360x640 at 2.0 text scale — light theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildUpdatesScreen(
          repository: MockUpdatesRepository(latency: Duration.zero),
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
          repository: MockUpdatesRepository(latency: Duration.zero),
          theme: AppTheme.dark,
          textScaleFactor: 2.0,
          surfaceSize: const Size(360, 640),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
