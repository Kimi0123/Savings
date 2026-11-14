import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/domain/entities/group_member.dart';
import 'package:broke_travelers/features/members/domain/entities/member_detail.dart';
import 'package:broke_travelers/features/members/domain/repositories/members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/members/presentation/screens/member_detail_screen.dart';
import 'package:broke_travelers/features/members/presentation/screens/members_screen.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/domain/entities/user_profile.dart';
import 'package:broke_travelers/features/profile/domain/repositories/profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

import '../../helpers/test_app.dart';

const _pendingRemovalMessage =
    'This member has payments waiting for verification. '
    'Resolve them before removing the member.';
const _lastTreasurerMessage = 'Assign another treasurer first.';
const _paymentHistoryNotice =
    "Their recorded payments stay in the group's records. "
    'Nothing is refunded or changed.';

AuthUser _demoOwner() => kDefaultTestAuthUser;

List<Override> _overrides(
  MockGroupStore store,
  AuthUser user, {
  ProfileRepository? profileRepository,
  MembersRepository? membersRepository,
}) {
  return [
    ...testAuthOverrides(fixedState: AuthState.authenticated(user)),
    mockGroupStoreProvider.overrideWithValue(store),
    dashboardRepositoryProvider.overrideWithValue(
      MockDashboardRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => user.id,
      ),
    ),
    membersRepositoryProvider.overrideWithValue(
      membersRepository ??
          MockMembersRepository(
            latency: Duration.zero,
            groups: store.groups,
            store: store,
            currentUser: () => user,
            currentUserId: () => user.id,
          ),
    ),
    groupsRepositoryProvider.overrideWithValue(
      MockGroupsRepository(
        latency: Duration.zero,
        groups: store.groups,
        store: store,
        currentUser: () => user,
      ),
    ),
    profileRepositoryProvider.overrideWithValue(
      profileRepository ??
          MockProfileRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user.id,
          ),
    ),
    transactionsRepositoryProvider.overrideWithValue(
      MockTransactionsRepository(
        latency: Duration.zero,
        store: store,
        groups: store.groups,
      ),
    ),
    updatesRepositoryProvider.overrideWithValue(
      MockUpdatesRepository(latency: Duration.zero, groups: store.groups),
    ),
  ];
}

GoRouter _membersRouter() => GoRouter(
  initialLocation: RouteNames.membersPath,
  routes: [
    GoRoute(
      path: RouteNames.membersPath,
      builder: (context, state) => const MembersScreen(),
      routes: [
        GoRoute(
          path: ':memberId',
          builder: (context, state) =>
              MemberDetailScreen(memberId: state.pathParameters['memberId']!),
        ),
      ],
    ),
  ],
);

Widget _membersApp({
  required MockGroupStore store,
  required AuthUser user,
  required GoRouter router,
  ProfileRepository? profileRepository,
  MembersRepository? membersRepository,
  ThemeData? theme,
}) => ProviderScope(
  overrides: _overrides(
    store,
    user,
    profileRepository: profileRepository,
    membersRepository: membersRepository,
  ),
  child: MaterialApp.router(
    routerConfig: router,
    theme: theme ?? AppTheme.light,
  ),
);

Future<void> _pumpMembersApp(
  WidgetTester tester, {
  required MockGroupStore store,
  required AuthUser user,
  required GoRouter router,
  ProfileRepository? profileRepository,
  MembersRepository? membersRepository,
}) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    _membersApp(
      store: store,
      user: user,
      router: router,
      profileRepository: profileRepository,
      membersRepository: membersRepository,
    ),
  );
  await tester.pumpAndSettle();
}

Widget _detailApp({
  required MockGroupStore store,
  required AuthUser user,
  required String memberId,
  required ThemeData theme,
  required Size size,
  required double textScale,
}) => ProviderScope(
  overrides: _overrides(store, user),
  child: MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: MemberDetailScreen(memberId: memberId),
    ),
  ),
);

Future<void> _openMember(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 250);
}

class _ControlledProfileRepository implements ProfileRepository {
  final Completer<UserProfile> completer = Completer<UserProfile>();

  @override
  Future<UserProfile> getProfile({required String groupId}) => completer.future;
}

class _FailingProfileRepository implements ProfileRepository {
  @override
  Future<UserProfile> getProfile({required String groupId}) async {
    throw StateError('profile unavailable');
  }
}

class _CountingMembersRepository implements MembersRepository {
  final MembersRepository delegate;
  final Duration removeDelay = const Duration(milliseconds: 150);
  int removeCalls = 0;

  _CountingMembersRepository({required this.delegate});

  @override
  Future<List<GroupMember>> getMembers({required String groupId}) =>
      delegate.getMembers(groupId: groupId);

  @override
  Future<MemberDetail?> getMemberDetail({
    required String groupId,
    required String memberId,
  }) => delegate.getMemberDetail(groupId: groupId, memberId: memberId);

  @override
  Future<void> setTreasurerRole({
    required String groupId,
    required String memberId,
    required bool isTreasurer,
  }) => delegate.setTreasurerRole(
    groupId: groupId,
    memberId: memberId,
    isTreasurer: isTreasurer,
  );

  @override
  Future<void> removeMember({
    required String groupId,
    required String memberId,
  }) async {
    removeCalls++;
    await Future<void>.delayed(removeDelay);
    await delegate.removeMember(groupId: groupId, memberId: memberId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('owner sees member management controls for Sita', (tester) async {
    final store = MockGroupStore();
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
    );
    await _openMember(tester, 'Sita');
    await _scrollTo(tester, find.text('Manage member'));

    expect(find.text('Manage member'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text('Treasurer'), findsOneWidget);
    expect(find.text('Remove from group'), findsOneWidget);
  });

  testWidgets("owner doesn't see a remove button on their own detail", (
    tester,
  ) async {
    final store = MockGroupStore();
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
    );
    await _openMember(tester, 'Nirvan (you)');
    await _scrollTo(tester, find.text('Manage member'));

    expect(find.text('Manage member'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text('Treasurer'), findsNWidgets(2));
    expect(find.text('Remove from group'), findsNothing);
  });

  testWidgets('non-owner cannot see member management controls', (
    tester,
  ) async {
    final store = MockGroupStore();
    final auth = MockAuthRepository(latency: Duration.zero, store: store);
    final registered = await auth.register(
      name: 'Member B',
      email: 'member-b@example.com',
      password: 'ValidPassword1',
    );
    await MockInvitationsRepository(
      store: store,
      currentUser: () => registered,
      now: () => DateTime(2026, 11, 10),
      latency: Duration.zero,
    ).acceptInvitation(code: 'HIMA2345');
    await auth.signOut();
    final member = await auth.signIn(
      email: 'member-b@example.com',
      password: 'ValidPassword1',
    );
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(tester, store: store, user: member, router: router);
    await _openMember(tester, 'Sita');

    expect(find.text('Manage member'), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text('Remove from group'), findsNothing);
  });

  testWidgets('hides member management while profile is loading', (
    tester,
  ) async {
    final store = MockGroupStore();
    final profileRepository = _ControlledProfileRepository();
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
      profileRepository: profileRepository,
    );
    await _openMember(tester, 'Sita');

    expect(find.text('Sita'), findsWidgets);
    expect(find.text('Manage member'), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);

    profileRepository.completer.complete(
      await MockProfileRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => _demoOwner().id,
      ).getProfile(groupId: 'g1'),
    );
  });

  testWidgets('hides member management when profile loading fails', (
    tester,
  ) async {
    final store = MockGroupStore();
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
      profileRepository: _FailingProfileRepository(),
    );
    await _openMember(tester, 'Sita');

    expect(find.text('Sita'), findsWidgets);
    expect(find.text('Manage member'), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('pending payment blocks Hari removal and preserves list entry', (
    tester,
  ) async {
    final store = MockGroupStore();
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
    );
    await _openMember(tester, 'Hari');
    await _scrollTo(tester, find.text('Remove from group'));
    await tester.tap(find.text('Remove from group'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text(_pendingRemovalMessage));

    expect(find.text(_pendingRemovalMessage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Hari'), findsOneWidget);
    expect(find.text('4 members'), findsOneWidget);
  });

  testWidgets('last treasurer cannot be removed from Nirvan', (tester) async {
    final store = MockGroupStore();
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
    );
    await _openMember(tester, 'Nirvan (you)');
    final treasurerSwitch = find.byType(SwitchListTile);
    await _scrollTo(tester, treasurerSwitch);

    expect(tester.widget<SwitchListTile>(treasurerSwitch).value, isTrue);
    await tester.tap(treasurerSwitch);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text(_lastTreasurerMessage));

    expect(find.text(_lastTreasurerMessage), findsOneWidget);
    expect(tester.widget<SwitchListTile>(treasurerSwitch).value, isTrue);
  });

  testWidgets(
    'removing Sita returns to list and Home reflects active members only',
    (tester) async {
      final store = MockGroupStore();
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: _overrides(store, _demoOwner()),
          child: const BrokeTravelersApp(),
        ),
      );
      await tester.pumpAndSettle();

      Finder navDestination(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      await tester.tap(navDestination('Members'));
      await tester.pumpAndSettle();
      await _openMember(tester, 'Sita');
      await _scrollTo(tester, find.text('Remove from group'));
      await tester.tap(find.text('Remove from group'));
      await tester.pumpAndSettle();

      expect(find.text(_paymentHistoryNotice), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();

      expect(find.text('Member removed'), findsOneWidget);
      expect(find.text('3 members'), findsOneWidget);
      expect(find.text('Sita'), findsNothing);

      await tester.tap(navDestination('Home'));
      await tester.pumpAndSettle();

      expect(find.text('NPR 7,300'), findsOneWidget);
      expect(find.text('NPR 1,400 of NPR 2,100'), findsOneWidget);
    },
  );

  testWidgets('double-tapping removal confirmation removes only once', (
    tester,
  ) async {
    final store = MockGroupStore();
    final countingRepository = _CountingMembersRepository(
      delegate: MockMembersRepository(
        latency: Duration.zero,
        groups: store.groups,
        store: store,
        currentUser: _demoOwner,
        currentUserId: () => _demoOwner().id,
      ),
    );
    final router = _membersRouter();
    addTearDown(router.dispose);

    await _pumpMembersApp(
      tester,
      store: store,
      user: _demoOwner(),
      router: router,
      membersRepository: countingRepository,
    );
    await _openMember(tester, 'Sita');
    await _scrollTo(tester, find.text('Remove from group'));
    await tester.tap(find.text('Remove from group'));
    await tester.pumpAndSettle();

    final confirm = find.widgetWithText(FilledButton, 'Remove');
    final position = tester.getCenter(confirm);
    await tester.tap(confirm);
    await tester.tapAt(position);
    await tester.pumpAndSettle();

    expect(countingRepository.removeCalls, 1);
    expect(store.groups['g1']!.findMember('m2')!.leftAt, isNotNull);
  });

  for (final size in [const Size(360, 640), const Size(320, 568)]) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final themeName = theme.brightness == Brightness.light ? 'light' : 'dark';

      testWidgets(
        'Sita detail has no overflow at ${size.width}x${size.height} in $themeName theme at 2x text',
        (tester) async {
          tester.view.physicalSize = Size(size.width * 3, size.height * 3);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final store = MockGroupStore();
          await tester.pumpWidget(
            _detailApp(
              store: store,
              user: _demoOwner(),
              memberId: 'm2',
              theme: theme,
              size: size,
              textScale: 2,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
