import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/dashboard/presentation/screens/home_screen.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

AuthUser? _currentUser(ProviderContainer container) =>
    switch (container.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    };

Widget _app(ProviderContainer container) => UncontrolledProviderScope(
  container: container,
  child: const BrokeTravelersApp(),
);

Finder _tab(WidgetTester tester, String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _selectTab(WidgetTester tester, String label) async {
  await tester.tap(_tab(tester, label));
  await tester.pumpAndSettle();
}

Future<void> _expectHomeBalance(WidgetTester tester) async {
  await _selectTab(tester, 'Home');
  await _selectTab(tester, 'Home');
  expect(find.byType(HomeScreen), findsOneWidget);
  await tester.drag(
    find.text('November 2026 contributions'),
    const Offset(0, 600),
  );
  await tester.pumpAndSettle();
  expect(find.text('NPR 7,300'), findsOneWidget);
  expect(find.text('Pending verification: NPR 700'), findsOneWidget);
}

Future<void> _openContributions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('November 2026 contributions'),
    250,
  );
  await tester.tap(find.text('November 2026 contributions'));
  await tester.pumpAndSettle();
  expect(find.text('Contributions'), findsOneWidget);
}

Future<void> _openPeriod(WidgetTester tester, String month) async {
  await tester.ensureVisible(find.text(month));
  await tester.tap(find.text(month));
  await tester.pumpAndSettle();
  expect(find.text(month), findsOneWidget);
}

Future<void> _backToContributions(WidgetTester tester) async {
  expect(await tester.binding.handlePopRoute(), isTrue);
  await tester.pumpAndSettle();
  expect(find.text('Contributions'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'contribution periods reflect membership changes without changing ledger totals',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = MockGroupStore();
      const owner = AuthUser(
        id: MockAuthData.demoUserId,
        name: MockAuthData.demoUserName,
        email: MockAuthData.demoUserEmail,
        groupId: MockAuthData.demoUserGroupId,
      );
      final auth = MockAuthRepository(
        latency: Duration.zero,
        store: store,
        restoredUser: owner,
      );
      late ProviderContainer container;
      AuthUser? user() => _currentUser(container);

      container = ProviderContainer(
        overrides: [
          mockGroupStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(auth),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
          dashboardRepositoryProvider.overrideWithValue(
            MockDashboardRepository(
              latency: Duration.zero,
              groups: store.groups,
              currentUserId: () => user()?.id,
            ),
          ),
          contributionsRepositoryProvider.overrideWithValue(
            MockContributionsRepository(
              latency: Duration.zero,
              groups: store.groups,
              currentUserId: () => user()?.id,
            ),
          ),
          membersRepositoryProvider.overrideWithValue(
            MockMembersRepository(
              latency: Duration.zero,
              groups: store.groups,
              store: store,
              currentUser: user,
              currentUserId: () => user()?.id,
              now: () => DateTime(2026, 11, 6),
            ),
          ),
          groupsRepositoryProvider.overrideWithValue(
            MockGroupsRepository(
              latency: Duration.zero,
              groups: store.groups,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 6),
            ),
          ),
          updatesRepositoryProvider.overrideWithValue(
            MockUpdatesRepository(
              latency: Duration.zero,
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 6),
            ),
          ),
          profileRepositoryProvider.overrideWithValue(
            MockProfileRepository(
              latency: Duration.zero,
              groups: store.groups,
              currentUserId: () => user()?.id,
            ),
          ),
          transactionsRepositoryProvider.overrideWithValue(
            MockTransactionsRepository(
              latency: Duration.zero,
              store: store,
              groups: store.groups,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(container));
      await tester.pumpAndSettle();
      await _expectHomeBalance(tester);
      await _openContributions(tester);

      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget);
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('3 of 4 members verified'), findsOneWidget);
      expect(find.text('NPR 2,100 received of NPR 2,800'), findsOneWidget);

      await _openPeriod(tester, 'November 2026');
      expect(find.text('Nirvan (you)'), findsOneWidget);
      expect(find.text('Hari'), findsOneWidget);
      await _backToContributions(tester);

      final authController = container.read(authControllerProvider.notifier);
      await authController.signOut();
      await tester.pumpAndSettle();
      await authController.register(
        name: 'Member B',
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await tester.pumpAndSettle();
      expect(find.text('Set up your group'), findsWidgets);

      await tester.tap(find.text('Join with an invitation code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'HIMA2345');
      await tester.tap(find.text('Join group'));
      await tester.pumpAndSettle();
      expect(store.groups['g1']!.activeRoster, hasLength(5));

      await authController.signOut();
      await tester.pumpAndSettle();
      await authController.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await tester.pumpAndSettle();
      await _expectHomeBalance(tester);
      await _openContributions(tester);

      expect(find.text('3 of 5 members verified'), findsOneWidget);
      expect(find.text('NPR 2,100 received of NPR 3,500'), findsOneWidget);
      for (final month in ['September 2026', 'October 2026']) {
        await _openPeriod(tester, month);
        expect(find.text('Expected total'), findsOneWidget);
        expect(find.text('NPR 2,800'), findsWidgets);
        expect(find.text('Member B (you)'), findsNothing);
        await _backToContributions(tester);
      }

      await _openPeriod(tester, 'November 2026');
      await tester.ensureVisible(find.text('Member B'));
      expect(find.text('Member B'), findsOneWidget);
      expect(find.text('Not submitted'), findsOneWidget);
      expect(find.text('NPR 3,500'), findsOneWidget);
      await _backToContributions(tester);

      await _selectTab(tester, 'Members');
      await tester.tap(find.text('Sita'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Remove from group'), 250);
      await tester.tap(find.text('Remove from group'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Member removed'), findsOneWidget);
      expect(store.groups['g1']!.activeRoster, hasLength(4));

      await _expectHomeBalance(tester);
      await _openContributions(tester);
      expect(find.text('2 of 4 members verified'), findsOneWidget);
      expect(find.text('NPR 2,100 received of NPR 2,800'), findsOneWidget);

      await _openPeriod(tester, 'November 2026');
      for (final name in ['Nirvan (you)', 'Ram', 'Hari', 'Member B']) {
        await tester.ensureVisible(find.text(name));
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Sita'), findsNothing);
      expect(find.text('NPR 2,800'), findsOneWidget);
      expect(find.text('NPR 2,100'), findsOneWidget);
      await _backToContributions(tester);

      await _openPeriod(tester, 'September 2026');
      await tester.ensureVisible(find.text('Sita'));
      expect(find.text('Sita'), findsOneWidget);
      expect(find.text('Member B (you)'), findsNothing);
      expect(find.text('Verified'), findsNWidgets(5));
    },
  );
}
