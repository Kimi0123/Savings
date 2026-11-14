import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/features/notifications/domain/repositories/updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

import '../helpers/test_app.dart';

Widget _buildApp({UpdatesRepository? updatesRepo}) {
  final store = MockGroupStore();
  return ProviderScope(
    overrides: [
      ...testAuthOverrides(),
      mockGroupStoreProvider.overrideWithValue(store),
      dashboardRepositoryProvider.overrideWithValue(
        MockDashboardRepository(latency: Duration.zero, store: store),
      ),
      membersRepositoryProvider.overrideWithValue(
        MockMembersRepository(latency: Duration.zero, store: store),
      ),
      transactionsRepositoryProvider.overrideWithValue(
        MockTransactionsRepository(latency: Duration.zero, store: store),
      ),
      updatesRepositoryProvider.overrideWithValue(
        updatesRepo ??
            MockUpdatesRepository(latency: Duration.zero, store: store),
      ),
      profileRepositoryProvider.overrideWithValue(
        MockProfileRepository(latency: Duration.zero),
      ),
    ],
    child: const BrokeTravelersApp(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('AppShell renders all 5 tabs and handles tab navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_buildApp());
    await tester.pumpAndSettle();

    Finder navDestination(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    // 1. Verify five tab labels are present in the navigation bar
    expect(navDestination('Home'), findsOneWidget);
    expect(navDestination('Members'), findsOneWidget);
    expect(navDestination('Activity'), findsOneWidget);
    expect(navDestination('Updates'), findsOneWidget);
    expect(navDestination('Profile'), findsOneWidget);

    // 2. Verify Home is initially selected and dashboard is shown
    NavigationBar navBar = tester.widget<NavigationBar>(
      find.byType(NavigationBar),
    );
    expect(navBar.selectedIndex, 0);
    expect(find.text('Verified balance'), findsOneWidget);

    // 3. Tap Members tab
    await tester.tap(navDestination('Members'));
    await tester.pumpAndSettle();
    navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 1);
    expect(find.text('4 members'), findsOneWidget);
    expect(find.text('Nirvan (you)'), findsOneWidget);

    // 4. Tap Activity tab
    await tester.tap(navDestination('Activity'));
    await tester.pumpAndSettle();
    navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 2);
    expect(find.text('14 transactions'), findsOneWidget);

    // 5. Tap Updates tab
    await tester.tap(navDestination('Updates'));
    await tester.pumpAndSettle();
    navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 3);
    expect(find.text('Payments awaiting verification'), findsOneWidget);

    // 6. Tap Profile tab
    await tester.tap(navDestination('Profile'));
    await tester.pumpAndSettle();
    navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 4);
    expect(find.text('Nirvan'), findsOneWidget);

    // 7. Re-tapping active Profile tab should not crash
    await tester.tap(navDestination('Profile'));
    await tester.pumpAndSettle();
    navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 4);
  });

  testWidgets(
    'AppShell Android back button returns to Home when on non-home tab',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // Navigate to Members tab (index 1)
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();

      var navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 1);

      // Simulate system pop route via binding
      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // The pop was consumed by PopScope and navigated to Home
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 0);
      expect(find.text('Verified balance'), findsOneWidget);
    },
  );

  testWidgets(
    'AppShell back navigation pops nested route first, then goes to Home, then exits',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // 1. Open Members tab
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();
      var navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 1);
      expect(find.text('4 members'), findsOneWidget);

      // 2. Open a member detail (Nirvan)
      await tester.tap(find.text('Nirvan (you)'));
      await tester.pumpAndSettle();
      expect(find.text('Verified contributions'), findsOneWidget);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 1);

      // 3. System back from detail returns to the members list (Members tab still selected)
      var handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 1);
      expect(find.text('4 members'), findsOneWidget);
      expect(find.text('Verified contributions'), findsNothing);

      // 4. Back again goes to Home tab
      handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 0);
      expect(find.text('Verified balance'), findsOneWidget);

      // 5. Back again exits (handlePopRoute returns false)
      handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isFalse);
    },
  );

  testWidgets(
    'Home contribution card opens nested contributions route and system back returns Home',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('November 2026 contributions'),
        250,
      );
      await tester.tap(find.text('November 2026 contributions'));
      await tester.pumpAndSettle();

      expect(find.text('Contributions'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Contributions'), findsNothing);
      expect(await tester.binding.handlePopRoute(), isFalse);
    },
  );

  testWidgets(
    're-tapping Home while on Contributions returns to the Home root',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('November 2026 contributions'),
        250,
      );
      await tester.tap(find.text('November 2026 contributions'));
      await tester.pumpAndSettle();
      expect(find.text('Contributions'), findsOneWidget);

      final homeTab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      );
      await tester.tap(homeTab);
      await tester.pumpAndSettle();

      expect(find.text('Contributions'), findsNothing);
    },
  );

  testWidgets(
    'Re-tapping active Members tab while on detail screen returns to members list root',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // Open Members tab
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();

      // Open member detail
      await tester.tap(find.text('Nirvan (you)'));
      await tester.pumpAndSettle();
      expect(find.text('Verified contributions'), findsOneWidget);

      // Re-tap active Members tab
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();

      // Returns to list root
      expect(find.text('4 members'), findsOneWidget);
      expect(find.text('Verified contributions'), findsNothing);
    },
  );

  testWidgets(
    'Switching tabs and returning preserves open member detail screen (indexedStack behavior)',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // Open Members tab
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();

      // Open member detail
      await tester.tap(find.text('Nirvan (you)'));
      await tester.pumpAndSettle();
      expect(find.text('Verified contributions'), findsOneWidget);

      // Switch to Home tab
      await tester.tap(navDestination('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Verified balance'), findsOneWidget);

      // Switch back to Members tab
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();

      // Open detail is preserved
      expect(find.text('Verified contributions'), findsOneWidget);
    },
  );

  testWidgets(
    'AppShell back navigation pops nested activity detail first, then goes to Home, then exits',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // 1. Open Activity tab
      await tester.tap(navDestination('Activity'));
      await tester.pumpAndSettle();
      var navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 2);
      expect(find.text('14 transactions'), findsOneWidget);

      // 2. Open a transaction detail (Hari's contribution)
      await tester.tap(find.text("Hari's contribution").first);
      await tester.pumpAndSettle();
      expect(find.text('Effect on balance'), findsOneWidget);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 2);

      // 3. System back returns to Activity list (Activity tab still selected)
      var handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 2);
      expect(find.text('14 transactions'), findsOneWidget);
      expect(find.text('Effect on balance'), findsNothing);

      // 4. Back again goes to Home tab
      handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 0);
      expect(find.text('Verified balance'), findsOneWidget);

      // 5. Back again exits (handlePopRoute returns false)
      handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isFalse);
    },
  );

  testWidgets(
    'Re-tapping active Activity tab while on detail screen returns to activity list root',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // Open Activity tab
      await tester.tap(navDestination('Activity'));
      await tester.pumpAndSettle();

      // Open transaction detail
      await tester.tap(find.text("Hari's contribution").first);
      await tester.pumpAndSettle();
      expect(find.text('Effect on balance'), findsOneWidget);

      // Re-tap active Activity tab
      await tester.tap(navDestination('Activity'));
      await tester.pumpAndSettle();

      // Returns to list root
      expect(find.text('14 transactions'), findsOneWidget);
      expect(find.text('Effect on balance'), findsNothing);
    },
  );

  testWidgets(
    'Switching to another tab while transaction detail is open then pressing back navigates to Home, leaving detail preserved',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // 1. Navigate to Activity tab and open transaction detail
      await tester.tap(navDestination('Activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Hari's contribution").first);
      await tester.pumpAndSettle();
      expect(find.text('Effect on balance'), findsOneWidget);

      // 2. Switch to Members tab (index 1)
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();
      var navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 1);
      expect(find.text('4 members'), findsOneWidget);

      // 3. System back pressed while on Members tab -> returns to Home tab (does NOT pop transaction detail)
      var handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 0);
      expect(find.text('Verified balance'), findsOneWidget);

      // 4. Return to Activity tab -> detail is still intact
      await tester.tap(navDestination('Activity'));
      await tester.pumpAndSettle();
      expect(find.text('Effect on balance'), findsOneWidget);

      // 5. Back from detail pops to Activity list
      handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.text('14 transactions'), findsOneWidget);
      expect(find.text('Effect on balance'), findsNothing);
    },
  );

  testWidgets(
    'Switching to another tab while member detail is open then pressing back navigates to Home, leaving detail preserved',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      // 1. Open Members tab and member detail
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nirvan (you)'));
      await tester.pumpAndSettle();
      expect(find.text('Verified contributions'), findsOneWidget);

      // 2. Switch to Activity tab (index 2)
      await tester.tap(navDestination('Activity'));
      await tester.pumpAndSettle();
      var navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 2);
      expect(find.text('14 transactions'), findsOneWidget);

      // 3. System back pressed while on Activity tab -> returns to Home tab (does NOT pop member detail)
      var handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 0);
      expect(find.text('Verified balance'), findsOneWidget);

      // 4. Return to Members tab -> detail is still intact
      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();
      expect(find.text('Verified contributions'), findsOneWidget);

      // 5. Back from detail pops to Members list
      handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.text('4 members'), findsOneWidget);
      expect(find.text('Verified contributions'), findsNothing);
    },
  );

  testWidgets(
    'tapping a recent activity row opens transaction detail; back returns to activity list',
    (WidgetTester tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      // The Home tab shows a RecentActivityCard inside a ListView.
      // e14 "Hari's contribution" is the most recent (2026-11-04, pending).
      // Scroll until the row is visible, then tap it.
      final rowFinder = find.text("Hari's contribution");
      await tester.scrollUntilVisible(rowFinder, 50);
      await tester.pumpAndSettle();

      // The row's InkWell calls context.go(RouteNames.activityDetailPath('e14')),
      // which switches the Activity branch to the detail route.
      await tester.tap(rowFinder);
      await tester.pumpAndSettle();

      // Transaction detail is now visible (Activity branch selected).
      expect(
        find.text(
          'Awaiting verification. Not included in the verified balance.',
        ),
        findsOneWidget,
      );
      final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.selectedIndex, 2); // Activity tab

      // Back: pops the detail, returns to Activity list.
      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.text('14 transactions'), findsOneWidget);
      expect(
        find.text(
          'Awaiting verification. Not included in the verified balance.',
        ),
        findsNothing,
      );
    },
  );

  group('AppShell Updates unread badge', () {
    testWidgets('badge shows 4 on Updates tab initially with correct Semantics', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      // The Semantics(label: '$unreadCount unread', excludeSemantics: true) on
      // the badged icon suppresses the icon's widget children and contributes
      // only "$n unread" to the merged destination node. The NavigationBar adds
      // the destination's label text ("Updates") and the tab index. The merged
      // node label must therefore contain "4 unread" and contain "Updates"
      // exactly once — confirming there is no duplication.
      final handle = tester.ensureSemantics();
      final mergedLabel = tester
          .getSemantics(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text('Updates'),
            ),
          )
          .label;
      expect(mergedLabel, contains('4 unread'));
      expect(mergedLabel, contains('Tab 4 of 5'));
      // "Updates" must appear exactly once in the merged label.
      expect(
        'Updates'.allMatches(mergedLabel).length,
        equals(1),
        reason: 'merged destination label must contain "Updates" exactly once',
      );
      handle.dispose();
    });

    testWidgets('badge disappears after Mark all read is tapped', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildApp());
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == '4 unread',
        ),
        findsOneWidget,
      );

      // Navigate to Updates tab
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Updates'),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Mark all read
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();

      // Badge is gone
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('4'),
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == '4 unread',
        ),
        findsNothing,
      );
    });

    testWidgets('count 0 shows no Badge widget', (WidgetTester tester) async {
      final allReadRepo = MockUpdatesRepository(
        latency: Duration.zero,
        updates: [
          UpdateItem(
            id: 'x1',
            kind: UpdateKind.announcement,
            title: 'Read update',
            body: 'body',
            createdAt: DateTime(2026, 1, 1),
            isRead: true,
          ),
        ],
      );

      await tester.pumpWidget(_buildApp(updatesRepo: allReadRepo));
      await tester.pumpAndSettle();

      // No Badge widget in NavigationBar
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byType(Badge),
        ),
        findsNothing,
      );
      expect(find.bySemanticsLabel(RegExp(r'\d+ unread')), findsNothing);
    });

    testWidgets('count 12 displays "9+" label and "12 unread" Semantics', (
      WidgetTester tester,
    ) async {
      final twelveUnread = List.generate(
        12,
        (i) => UpdateItem(
          id: 'u$i',
          kind: UpdateKind.announcement,
          title: 'Update $i',
          body: 'Body $i',
          createdAt: DateTime(2026, 11, 1).add(Duration(minutes: i)),
          isRead: false,
        ),
      );

      final repo = MockUpdatesRepository(
        latency: Duration.zero,
        updates: twelveUnread,
      );

      await tester.pumpWidget(_buildApp(updatesRepo: repo));
      await tester.pumpAndSettle();

      // Badge label shows "9+"
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('9+'),
        ),
        findsOneWidget,
      );
      // Semantics label announces the real count: 12
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == '12 unread',
        ),
        findsOneWidget,
      );
    });
  });
}
