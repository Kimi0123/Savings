import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

Widget _buildApp() {
  return ProviderScope(
    overrides: [
      dashboardRepositoryProvider.overrideWithValue(
        const MockDashboardRepository(latency: Duration.zero),
      ),
      membersRepositoryProvider.overrideWithValue(
        const MockMembersRepository(latency: Duration.zero),
      ),
      transactionsRepositoryProvider.overrideWithValue(
        const MockTransactionsRepository(latency: Duration.zero),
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
    expect(
      find.text('Announcements and reminders will appear here.'),
      findsOneWidget,
    );

    // 6. Tap Profile tab
    await tester.tap(navDestination('Profile'));
    await tester.pumpAndSettle();
    navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 4);
    expect(find.text('Appearance'), findsOneWidget);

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
}
