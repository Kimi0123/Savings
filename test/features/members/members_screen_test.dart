import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/domain/entities/group_member.dart';
import 'package:broke_travelers/features/members/domain/entities/member_detail.dart';
import 'package:broke_travelers/features/members/domain/repositories/members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/members/presentation/screens/members_screen.dart';
import 'package:broke_travelers/shared/widgets/app_error_state.dart';

import '../../helpers/test_app.dart';

class _CompleterMembersRepository implements MembersRepository {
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
  final completer = Completer<List<GroupMember>>();

  @override
  Future<List<GroupMember>> getMembers({required String groupId}) =>
      completer.future;

  @override
  Future<MemberDetail?> getMemberDetail({
    required String groupId,
    required String memberId,
  }) async => null;
}

class _FlakyMembersRepository implements MembersRepository {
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
  Future<List<GroupMember>> getMembers({required String groupId}) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Network connection timed out');
    }
    return MockMembersRepository(
      latency: Duration.zero,
    ).getMembers(groupId: groupId);
  }

  @override
  Future<MemberDetail?> getMemberDetail({
    required String groupId,
    required String memberId,
  }) => MockMembersRepository(
    latency: Duration.zero,
  ).getMemberDetail(groupId: groupId, memberId: memberId);
}

Widget _buildMembersScreen({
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
        child: const MembersScreen(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('MembersScreen', () {
    testWidgets('shows skeleton during loading, then renders member data', (
      WidgetTester tester,
    ) async {
      final fakeRepo = _CompleterMembersRepository();

      await tester.pumpWidget(_buildMembersScreen(repository: fakeRepo));
      await tester.pump();

      // Loading state: Skeleton is visible
      expect(find.byType(Card), findsOneWidget);
      expect(find.text('4 members'), findsNothing);

      // Complete future with default roster
      final defaultMembers = await MockMembersRepository(
        latency: Duration.zero,
      ).getMembers(groupId: 'g1');
      fakeRepo.completer.complete(defaultMembers);

      await tester.pumpAndSettle();

      // Data state rendered
      expect(find.text('4 members'), findsOneWidget);
      expect(find.text('Nirvan (you)'), findsOneWidget);
      expect(find.text('Sita'), findsOneWidget);
      expect(find.text('Ram'), findsOneWidget);
      expect(find.text('Hari'), findsOneWidget);

      // Role chips
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Treasurer'), findsOneWidget);
      expect(find.text('Member'), findsNWidgets(3));

      // Status chips: 3 verified, 1 pendingVerification
      expect(find.text('Verified'), findsNWidgets(3));
      expect(find.text('Pending verification'), findsOneWidget);
    });

    testWidgets(
      'Repository throws on first call -> shows AppErrorState with friendly message -> tap Try again -> succeeds',
      (WidgetTester tester) async {
        final flakyRepo = _FlakyMembersRepository();

        await tester.pumpWidget(_buildMembersScreen(repository: flakyRepo));
        await tester.pumpAndSettle();

        // Error state displayed
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(
          find.text(
            "We couldn't load your group's members. Check your connection and try again.",
          ),
          findsOneWidget,
        );

        // Raw exception text is never leaked
        expect(
          find.textContaining('Network connection timed out'),
          findsNothing,
        );

        // Tap "Try again" button
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();

        // Succeeds on second call and renders list
        expect(flakyRepo.callCount, equals(2));
        expect(find.byType(AppErrorState), findsNothing);
        expect(find.text('4 members'), findsOneWidget);
        expect(find.text('Nirvan (you)'), findsOneWidget);
      },
    );

    testWidgets('pull to refresh triggers data reload', (
      WidgetTester tester,
    ) async {
      final repo = MockMembersRepository(latency: Duration.zero);

      await tester.pumpWidget(_buildMembersScreen(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('4 members'), findsOneWidget);

      // Trigger pull to refresh gesture
      await tester.fling(
        find.byType(ListView),
        const Offset(0.0, 300.0),
        1000.0,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('4 members'), findsOneWidget);
    });

    testWidgets('tapping a member row navigates to member detail route', (
      WidgetTester tester,
    ) async {
      final router = GoRouter(
        initialLocation: RouteNames.membersPath,
        routes: [
          GoRoute(
            path: RouteNames.membersPath,
            builder: (context, state) => const MembersScreen(),
            routes: [
              GoRoute(
                path: ':memberId',
                builder: (context, state) {
                  final id = state.pathParameters['memberId'];
                  return Scaffold(body: Text('Detail for $id'));
                },
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(),
            membersRepositoryProvider.overrideWithValue(
              MockMembersRepository(latency: Duration.zero),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Nirvan row
      await tester.tap(find.text('Nirvan (you)'));
      await tester.pumpAndSettle();

      // Verifies navigation to detail screen with memberId 'm1'
      expect(find.text('Detail for m1'), findsOneWidget);
    });

    testWidgets(
      'shows friendly error state when GroupAccessException is thrown',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildMembersScreen(
            authOverrides: testAuthOverrides(restoredUser: kTestUserNoGroup),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsOneWidget);
        expect(
          find.text(
            "We couldn't load your group's members. Check your connection and try again.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('GroupAccessException'), findsNothing);
      },
    );

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      testWidgets(
        'renders without overflow at 360x640 with text scale 2.0 in $themeName theme',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(360 * 3, 640 * 3);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildMembersScreen(
              repository: MockMembersRepository(latency: Duration.zero),
              theme: themeData,
              textScaleFactor: 2.0,
              surfaceSize: const Size(360, 640),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Nirvan (you)'), findsOneWidget);
          expect(find.text('4 members'), findsOneWidget);
        },
      );
    }
  });
}
