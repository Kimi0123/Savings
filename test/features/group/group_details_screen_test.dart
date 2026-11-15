import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/domain/entities/group.dart';
import 'package:broke_travelers/features/group/domain/repositories/groups_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/group_details_screen.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/domain/entities/user_profile.dart';
import 'package:broke_travelers/features/profile/domain/repositories/profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';

class _CompleterProfileRepository implements ProfileRepository {
  final completer = Completer<UserProfile>();
  @override
  Future<UserProfile> getProfile({required String groupId}) => completer.future;
}

class _ThrowingProfileRepository implements ProfileRepository {
  @override
  Future<UserProfile> getProfile({required String groupId}) =>
      Future<UserProfile>.error(Exception('offline'));
}

class _FlakyGroupsRepository implements GroupsRepository {
  var calls = 0;
  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) => throw UnimplementedError();
  @override
  Future<Group> getGroup({required String groupId}) async {
    calls++;
    if (calls == 1) throw Exception('offline');
    return MockGroupsRepository(
      latency: Duration.zero,
    ).getGroup(groupId: groupId);
  }

  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

class _CompleterGroupsRepository implements GroupsRepository {
  final completer = Completer<Group>();
  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) => throw UnimplementedError();
  @override
  Future<Group> getGroup({required String groupId}) => completer.future;
  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

class _DeniedGroupsRepository implements GroupsRepository {
  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) => throw UnimplementedError();
  @override
  Future<Group> getGroup({required String groupId}) =>
      Future<Group>.error(const GroupAccessException());
  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

Widget _screen({
  GroupsRepository? groups,
  ProfileRepository? profile,
  ThemeData? theme,
  Size size = const Size(390, 844),
  double scale = 1,
}) => ProviderScope(
  overrides: [
    ...testAuthOverrides(),
    groupsRepositoryProvider.overrideWithValue(
      groups ?? MockGroupsRepository(latency: Duration.zero),
    ),
    profileRepositoryProvider.overrideWithValue(
      profile ?? MockProfileRepository(latency: Duration.zero),
    ),
  ],
  child: MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: const GroupDetailsScreen(),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('shows group data and loaded viewer roles', (tester) async {
    await tester.pumpWidget(
      _screen(
        groups: MockGroupsRepository(latency: Duration.zero),
        profile: MockProfileRepository(latency: Duration.zero),
      ),
    );
    await tester.pumpAndSettle();
    for (final text in [
      'Himalayan Crew',
      'NPR 700',
      '5th of each month',
      '4',
      '1 September 2026',
      'Owner',
      'Treasurer',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('shows group skeleton then data', (tester) async {
    final groups = _CompleterGroupsRepository();
    await tester.pumpWidget(_screen(groups: groups));
    await tester.pump();
    expect(find.text('Himalayan Crew'), findsNothing);
    groups.completer.complete(
      await MockGroupsRepository(
        latency: Duration.zero,
      ).getGroup(groupId: 'g1'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Himalayan Crew'), findsOneWidget);
  });

  testWidgets('group error retries with the real provider', (tester) async {
    await tester.pumpWidget(_screen(groups: _FlakyGroupsRepository()));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "We couldn't load your group. Check your connection and try again.",
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Himalayan Crew'), findsOneWidget);
  });

  testWidgets('GroupAccessException uses the friendly error only', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(groups: _DeniedGroupsRepository()));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "We couldn't load your group. Check your connection and try again.",
      ),
      findsOneWidget,
    );
    expect(find.textContaining('GroupAccessException'), findsNothing);
    expect(find.textContaining('g1'), findsNothing);
  });

  testWidgets('roles skeleton, error omission, and data chips', (tester) async {
    final profile = _CompleterProfileRepository();
    await tester.pumpWidget(
      _screen(
        groups: MockGroupsRepository(latency: Duration.zero),
        profile: profile,
      ),
    );
    await tester.pump();
    expect(find.text('Your role'), findsNothing);
    profile.completer.complete(
      await MockProfileRepository(
        latency: Duration.zero,
      ).getProfile(groupId: 'g1'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Owner'), findsOneWidget);

    await tester.pumpWidget(
      _screen(
        groups: MockGroupsRepository(latency: Duration.zero),
        profile: _ThrowingProfileRepository(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your role'), findsNothing);
    expect(find.text('No roles assigned'), findsNothing);
  });
}
