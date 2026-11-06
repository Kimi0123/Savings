import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/group_details_screen.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/profile/presentation/screens/profile_screen.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

import '../helpers/test_app.dart';

Widget _app() => ProviderScope(
  overrides: [
    ...testAuthOverrides(),
    dashboardRepositoryProvider.overrideWithValue(
      MockDashboardRepository(latency: Duration.zero),
    ),
    membersRepositoryProvider.overrideWithValue(
      MockMembersRepository(latency: Duration.zero),
    ),
    transactionsRepositoryProvider.overrideWithValue(
      MockTransactionsRepository(latency: Duration.zero),
    ),
    updatesRepositoryProvider.overrideWithValue(
      MockUpdatesRepository(latency: Duration.zero),
    ),
    profileRepositoryProvider.overrideWithValue(
      MockProfileRepository(latency: Duration.zero),
    ),
    groupsRepositoryProvider.overrideWithValue(
      MockGroupsRepository(latency: Duration.zero),
    ),
  ],
  child: const BrokeTravelersApp(),
);

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('system back pops group details, then Home, then exits', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(_tab('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Group details'));
    await tester.pumpAndSettle();
    expect(find.text('Group details'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(GroupDetailsScreen), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(await tester.binding.handlePopRoute(), isFalse);
  });

  testWidgets('re-tapping Profile returns group details to Profile root', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(_tab('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Group details'));
    await tester.pumpAndSettle();
    await tester.tap(_tab('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Group details'), findsOneWidget);
    expect(find.text('Nirvan'), findsOneWidget);
  });
}
