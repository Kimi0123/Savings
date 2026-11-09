import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/core/providers/theme_mode_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/providers/invitations_providers.dart';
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

Future<void> _expectOwnerSnapshot(
  WidgetTester tester, {
  required int memberCount,
  required List<String> memberNames,
  required String monthlyTarget,
  required String verifiedThisPeriod,
  required String verifiedMembers,
}) async {
  await _selectTab(tester, 'Home');
  expect(find.text('NPR 7,300'), findsOneWidget);
  expect(find.text('Pending verification: NPR 700'), findsOneWidget);
  expect(find.text('$verifiedThisPeriod of $monthlyTarget'), findsOneWidget);
  expect(find.text(verifiedMembers), findsOneWidget);

  await _selectTab(tester, 'Activity');
  expect(find.text('14 transactions'), findsOneWidget);
  expect(find.text("Sita's contribution"), findsWidgets);

  await _selectTab(tester, 'Members');
  await _selectTab(tester, 'Members');
  expect(
    find.text('$memberCount members'),
    findsOneWidget,
    reason: tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .join(' | '),
  );
  for (final name in memberNames) {
    expect(find.text(name), findsOneWidget);
  }
  if (!memberNames.contains('Sita')) {
    expect(find.text('Sita'), findsNothing);
  }
}

Future<void> _openMember(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

Future<void> _removeMember(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Remove from group'), 250);
  await tester.tap(find.text('Remove from group'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Remove'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'member removal and rejoin preserves recorded history and active obligations',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = MockGroupStore();
      final auth = MockAuthRepository(latency: Duration.zero, store: store);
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
          invitationsRepositoryProvider.overrideWithValue(
            MockInvitationsRepository(
              store: store,
              currentUser: user,
              now: () => DateTime(2026, 11, 6),
              latency: Duration.zero,
            ),
          ),
          updatesRepositoryProvider.overrideWithValue(
            MockUpdatesRepository(latency: Duration.zero, groups: store.groups),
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
          themeModeProvider.overrideWith(() => _FixedLightThemeModeNotifier()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(container));
      await tester.pumpAndSettle();

      final authController = container.read(authControllerProvider.notifier);
      await authController.register(
        name: 'Rejoiner B',
        email: 'member-b@example.com',
        password: 'ValidPassword1',
      );
      await tester.pumpAndSettle();
      final member = _currentUser(container)!;
      expect(find.text('Set up your group'), findsWidgets);

      await tester.tap(find.text('Join with an invitation code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'HIMA2345');
      await tester.tap(find.text('Join group'));
      await tester.pumpAndSettle();
      expect(find.text('Himalayan Crew'), findsWidgets);
      expect(store.groups['g1']!.activeRoster, hasLength(5));

      final firstMemberEntry = store.groups['g1']!.roster.singleWhere(
        (rosterMember) => rosterMember.userId == member.id,
      );
      await authController.signOut();
      await tester.pumpAndSettle();
      expect(find.text('Create account'), findsOneWidget);

      await authController.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await tester.pumpAndSettle();
      await _expectOwnerSnapshot(
        tester,
        memberCount: 5,
        memberNames: const [
          'Nirvan (you)',
          'Sita',
          'Ram',
          'Hari',
          'Rejoiner B',
        ],
        monthlyTarget: 'NPR 3,500',
        verifiedThisPeriod: 'NPR 2,100',
        verifiedMembers: '3 of 5 members verified',
      );

      await _selectTab(tester, 'Members');
      await _openMember(tester, 'Rejoiner B');
      final treasurerSwitch = find.byType(SwitchListTile);
      await tester.scrollUntilVisible(treasurerSwitch, 250);
      expect(tester.widget<SwitchListTile>(treasurerSwitch).value, isFalse);
      await tester.tap(treasurerSwitch);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(treasurerSwitch).value, isTrue);
      await _expectOwnerSnapshot(
        tester,
        memberCount: 5,
        memberNames: const [
          'Nirvan (you)',
          'Sita',
          'Ram',
          'Hari',
          'Rejoiner B',
        ],
        monthlyTarget: 'NPR 3,500',
        verifiedThisPeriod: 'NPR 2,100',
        verifiedMembers: '3 of 5 members verified',
      );

      await _selectTab(tester, 'Members');
      await _openMember(tester, 'Sita');
      await _removeMember(tester);
      expect(find.text('Member removed'), findsOneWidget);
      await _expectOwnerSnapshot(
        tester,
        memberCount: 4,
        memberNames: const ['Nirvan (you)', 'Ram', 'Hari', 'Rejoiner B'],
        monthlyTarget: 'NPR 2,800',
        verifiedThisPeriod: 'NPR 1,400',
        verifiedMembers: '2 of 4 members verified',
      );

      await _selectTab(tester, 'Members');
      await _openMember(tester, 'Rejoiner B');
      await _removeMember(tester);
      expect(find.text('Member removed'), findsOneWidget);
      await _expectOwnerSnapshot(
        tester,
        memberCount: 3,
        memberNames: const ['Nirvan (you)', 'Ram', 'Hari'],
        monthlyTarget: 'NPR 2,100',
        verifiedThisPeriod: 'NPR 1,400',
        verifiedMembers: '2 of 3 members verified',
      );

      await _selectTab(tester, 'Profile');
      await tester.tap(find.text('Group details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Invitations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();
      final visibleCodes = tester
          .widgetList<Text>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  RegExp(
                    r'^[A-Z2-9]{4}-[A-Z2-9]{4}$',
                  ).hasMatch(widget.data ?? ''),
            ),
          )
          .map((text) => text.data!)
          .toList();
      final newInvitationCode = visibleCodes.firstWhere(
        (code) => code != 'HIMA-2345',
      );
      await _expectOwnerSnapshot(
        tester,
        memberCount: 3,
        memberNames: const ['Nirvan (you)', 'Ram', 'Hari'],
        monthlyTarget: 'NPR 2,100',
        verifiedThisPeriod: 'NPR 1,400',
        verifiedMembers: '2 of 3 members verified',
      );

      await authController.signOut();
      await tester.pumpAndSettle();
      await authController.signIn(
        email: member.email,
        password: 'ValidPassword1',
      );
      await tester.pumpAndSettle();
      expect(_currentUser(container)?.groupId, isNull);
      expect(find.text('Set up your group'), findsWidgets);

      await tester.tap(find.text('Join with an invitation code'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        newInvitationCode.replaceAll('-', ''),
      );
      await tester.tap(find.text('Join group'));
      await tester.pumpAndSettle();
      expect(find.text('Himalayan Crew'), findsWidgets);
      expect(_currentUser(container)?.groupId, 'g1');
      expect(store.groups['g1']!.activeRoster, hasLength(4));

      final memberEntries = store.groups['g1']!.roster
          .where((rosterMember) => rosterMember.userId == member.id)
          .toList();
      expect(memberEntries, hasLength(2));
      expect(memberEntries.first.id, firstMemberEntry.id);
      expect(memberEntries.last.id, isNot(firstMemberEntry.id));
      expect(memberEntries.first.leftAt, isNotNull);
      expect(memberEntries.last.leftAt, isNull);

      await authController.signOut();
      await tester.pumpAndSettle();
      await authController.signIn(
        email: MockAuthData.demoUserEmail,
        password: MockAuthData.demoUserPassword,
      );
      await tester.pumpAndSettle();
      await _expectOwnerSnapshot(
        tester,
        memberCount: 4,
        memberNames: const ['Nirvan (you)', 'Ram', 'Hari', 'Rejoiner B'],
        monthlyTarget: 'NPR 2,800',
        verifiedThisPeriod: 'NPR 1,400',
        verifiedMembers: '2 of 4 members verified',
      );
    },
  );
}

class _FixedLightThemeModeNotifier extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.light;
}
