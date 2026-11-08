import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/domain/entities/group_member.dart';
import 'package:broke_travelers/features/members/domain/entities/member_detail.dart';
import 'package:broke_travelers/features/members/domain/repositories/members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/members/presentation/screens/member_detail_screen.dart';
import 'package:broke_travelers/features/members/presentation/screens/members_screen.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/shared/widgets/app_empty_state.dart';
import 'package:broke_travelers/shared/widgets/app_error_state.dart';

import '../../helpers/test_app.dart';

class _FlakyDetailRepository implements MembersRepository {
  @override
  Future<void> setTreasurerRole({
    required String groupId,
    required String memberId,
    required bool isTreasurer,
  }) async {}
  @override
  Future<void> removeMember({
    required String groupId,
    required String memberId,
  }) async {}
  int callCount = 0;

  @override
  Future<List<GroupMember>> getMembers({required String groupId}) =>
      MockMembersRepository(
        latency: Duration.zero,
      ).getMembers(groupId: groupId);

  @override
  Future<MemberDetail?> getMemberDetail({
    required String groupId,
    required String memberId,
  }) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Server error');
    }
    return MockMembersRepository(
      latency: Duration.zero,
    ).getMemberDetail(groupId: groupId, memberId: memberId);
  }
}

Widget _buildDetailScreen({
  required String memberId,
  MembersRepository? repository,
  List<Override>? authOverrides,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
}) {
  return ProviderScope(
    overrides: [
      ...authOverrides ?? testAuthOverrides(),
      if (repository != null)
        membersRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: MemberDetailScreen(memberId: memberId),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('MemberDetailScreen', () {
    testWidgets('renders Nirvan detail correctly with totals and history', (
      WidgetTester tester,
    ) async {
      final repo = MockMembersRepository(latency: Duration.zero);

      await tester.pumpWidget(
        _buildDetailScreen(memberId: 'm1', repository: repo),
      );
      await tester.pumpAndSettle();

      // Profile card
      expect(find.text('Nirvan (you)'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Treasurer'), findsOneWidget);
      expect(find.text('Member since 1 Sep 2026'), findsOneWidget);

      // Summary card
      expect(find.text('Verified contributions'), findsOneWidget);
      expect(find.text('NPR 2,100'), findsOneWidget);
      expect(find.text('3 months verified'), findsOneWidget);
      expect(find.text('Pending verification'), findsOneWidget);
      expect(find.text('NPR 0'), findsOneWidget);
      expect(find.text('No pending payments'), findsOneWidget);

      // History card
      expect(find.text('Contribution history'), findsOneWidget);
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('1 Nov'), findsOneWidget);
      expect(find.text('1 Oct'), findsOneWidget);
      expect(find.text('1 Sep'), findsOneWidget);
    });

    testWidgets(
      'renders Hari detail with pending note and non-zero pending total',
      (WidgetTester tester) async {
        final repo = MockMembersRepository(latency: Duration.zero);

        await tester.pumpWidget(
          _buildDetailScreen(memberId: 'm4', repository: repo),
        );
        await tester.pumpAndSettle();

        // Profile card and AppBar
        expect(
          find.text('Hari'),
          findsNWidgets(2),
        ); // AppBar title + Profile card name
        expect(find.text('Member'), findsOneWidget);

        // Summary card
        expect(find.text('NPR 1,400'), findsOneWidget);
        expect(find.text('2 months verified'), findsOneWidget);
        expect(
          find.text('NPR 700'),
          findsNWidgets(4),
        ); // summary pendingTotal + 3 history rows
        final noteFinder = find.text('Not included in verified total');
        expect(noteFinder, findsOneWidget);
        final textWidget = tester.widget<Text>(noteFinder);
        expect(
          textWidget.style?.color,
          equals(AppTheme.light.colorScheme.onSurfaceVariant),
        );
      },
    );

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      testWidgets(
        'pending note text color equals onSurfaceVariant in $themeName theme',
        (WidgetTester tester) async {
          final repo = MockMembersRepository(latency: Duration.zero);

          await tester.pumpWidget(
            _buildDetailScreen(
              memberId: 'm4',
              repository: repo,
              theme: themeData,
            ),
          );
          await tester.pumpAndSettle();

          final noteFinder = find.text('Not included in verified total');
          expect(noteFinder, findsOneWidget);
          final textWidget = tester.widget<Text>(noteFinder);
          expect(
            textWidget.style?.color,
            equals(themeData.colorScheme.onSurfaceVariant),
          );
        },
      );
    }

    testWidgets('shows AppEmptyState when member is not found', (
      WidgetTester tester,
    ) async {
      final repo = MockMembersRepository(latency: Duration.zero);

      await tester.pumpWidget(
        _buildDetailScreen(memberId: 'unknown_id', repository: repo),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('Member not found'), findsOneWidget);
      expect(
        find.text('This member could not be found in your group.'),
        findsOneWidget,
      );
      expect(find.textContaining('unknown_id'), findsNothing);
    });

    testWidgets('shows friendly error and retries on tap', (
      WidgetTester tester,
    ) async {
      final flakyRepo = _FlakyDetailRepository();

      await tester.pumpWidget(
        _buildDetailScreen(memberId: 'm1', repository: flakyRepo),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(
        find.text(
          "We couldn't load member details. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Server error'), findsNothing);

      // Tap "Try again"
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(flakyRepo.callCount, equals(2));
      expect(find.byType(AppErrorState), findsNothing);
      expect(find.text('Nirvan (you)'), findsOneWidget);
    });

    testWidgets('refreshes Treasurer role after confirming a change', (
      WidgetTester tester,
    ) async {
      final store = MockGroupStore();
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(
        initialLocation: RouteNames.membersPath,
        routes: [
          GoRoute(
            path: RouteNames.membersPath,
            builder: (context, state) => const MembersScreen(),
            routes: [
              GoRoute(
                path: ':memberId',
                builder: (context, state) => MemberDetailScreen(
                  memberId: state.pathParameters['memberId']!,
                ),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            mockGroupStoreProvider.overrideWithValue(store),
            membersRepositoryProvider.overrideWithValue(
              MockMembersRepository(
                latency: Duration.zero,
                groups: store.groups,
                store: store,
                currentUser: () => kDefaultTestAuthUser,
                currentUserId: () => kDefaultTestAuthUser.id,
              ),
            ),
            profileRepositoryProvider.overrideWithValue(
              MockProfileRepository(
                latency: Duration.zero,
                groups: store.groups,
                currentUserId: () => kDefaultTestAuthUser.id,
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sita'));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MemberDetailScreen)),
      );
      final profile = await container.read(profileProvider.future);
      expect(profile.roles.map((role) => role.name), contains('owner'));
      await tester.pumpAndSettle();

      final treasurerSwitch = find.byType(SwitchListTile);
      expect(tester.widget<SwitchListTile>(treasurerSwitch).value, isFalse);
      await tester.tap(treasurerSwitch);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(treasurerSwitch).value, isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp(r'^Sita, .*Treasurer')),
        findsOneWidget,
      );
      expect(find.text('Treasurer'), findsNWidgets(2));
    });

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
            _buildDetailScreen(
              memberId: 'm1',
              repository: MockMembersRepository(latency: Duration.zero),
              theme: themeData,
              textScaleFactor: 2.0,
              surfaceSize: const Size(360, 640),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Nirvan (you)'), findsOneWidget);
        },
      );
    }
  });
}
