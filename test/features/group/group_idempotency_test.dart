import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/group/domain/entities/group.dart';
import 'package:broke_travelers/features/group/domain/entities/invitation.dart';
import 'package:broke_travelers/features/group/domain/repositories/groups_repository.dart';
import 'package:broke_travelers/features/group/domain/repositories/invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/providers/invitations_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/create_group_screen.dart';
import 'package:broke_travelers/features/group/presentation/screens/join_group_screen.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

final _testGroup = Group(
  id: 'g-test-1',
  name: 'Test Group',
  monthlyContribution: const Money.paisa(50000),
  dueDay: 10,
  createdAt: DateTime(2026, 11, 1),
  memberCount: 1,
);

class _RecordingGroupsRepository implements GroupsRepository {
  final List<String?> recordedKeys = [];
  bool failNext = false;

  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) async {
    recordedKeys.add(idempotencyKey);
    if (failNext) {
      failNext = false;
      throw const ApiException(
        code: 'network_error',
        message: 'Network timeout',
      );
    }
    return _testGroup;
  }

  @override
  Future<Group> getGroup({required String groupId}) =>
      throw UnimplementedError();

  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) => throw UnimplementedError();
}

class _RecordingInvitationsRepository implements InvitationsRepository {
  final List<String?> recordedKeys = [];
  bool failNext = false;

  @override
  Future<Group> acceptInvitation({
    required String code,
    String? idempotencyKey,
  }) async {
    recordedKeys.add(idempotencyKey);
    if (failNext) {
      failNext = false;
      throw const ApiException(
        code: 'network_error',
        message: 'Network timeout',
      );
    }
    return _testGroup;
  }

  @override
  Future<Invitation> createInvitation({
    required String groupId,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<List<Invitation>> getInvitations({required String groupId}) =>
      throw UnimplementedError();

  @override
  Future<void> revokeInvitation({
    required String groupId,
    required String invitationId,
  }) => throw UnimplementedError();
}

void _selectDueDay(WidgetTester tester, int day) {
  final dueDay = tester.widget<DropdownButton<int>>(
    find.byWidgetPredicate((widget) => widget is DropdownButton<int>),
  );
  dueDay.onChanged!(day);
}

void main() {
  group('CreateGroupScreen Idempotency', () {
    testWidgets(
      'reuses same idempotency key on retry after network error, fresh key after field change',
      (tester) async {
        final repo = _RecordingGroupsRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...testAuthOverrides(restoredUser: kTestUserNoGroup),
              groupsRepositoryProvider.overrideWithValue(repo),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const CreateGroupScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Fill in valid form
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.first, 'Summit Club');
        await tester.enterText(fields.at(1), '500');
        _selectDueDay(tester, 15);
        await tester.pumpAndSettle();

        // 1. Submit with failure
        repo.failNext = true;
        await tester.tap(find.text('Create group'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 1);
        final firstKey = repo.recordedKeys[0];
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));
        expect(
          find.text("We couldn't create your group. Please try again."),
          findsOneWidget,
        );

        // 2. Retry without editing fields -> reuses same key
        repo.failNext = true;
        await tester.tap(find.text('Create group'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 2);
        expect(repo.recordedKeys[1], equals(firstKey));

        // 3. Edit name -> form change discards key
        await tester.enterText(fields.first, 'Summit Club 2');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Create group'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 3);
        expect(repo.recordedKeys[2], isNot(equals(firstKey)));
      },
    );

    testWidgets('fresh key generated after successful create', (tester) async {
      final repo = _RecordingGroupsRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(restoredUser: kTestUserNoGroup),
            groupsRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const CreateGroupScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'Everest Club');
      await tester.enterText(fields.at(1), '600');
      _selectDueDay(tester, 10);
      await tester.pumpAndSettle();

      // Submit 1 (succeeds)
      await tester.tap(find.text('Create group'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 1);
      final firstKey = repo.recordedKeys[0];
      expect(firstKey, isNotNull);

      // Submit 2 (after successful submit)
      await tester.tap(find.text('Create group'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(firstKey)));
    });
  });

  group('JoinGroupScreen Idempotency', () {
    testWidgets(
      'reuses same idempotency key on retry after network error, fresh key after code change',
      (tester) async {
        final repo = _RecordingInvitationsRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...testAuthOverrides(restoredUser: kTestUserNoGroup),
              invitationsRepositoryProvider.overrideWithValue(repo),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const JoinGroupScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter valid code (8 characters uppercase Base32)
        await tester.enterText(find.byType(TextFormField), 'HIMA2345');
        await tester.pumpAndSettle();

        // 1. Submit with failure
        repo.failNext = true;
        await tester.tap(find.text('Join group'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 1);
        final firstKey = repo.recordedKeys[0];
        expect(firstKey, isNotNull);
        expect(firstKey!.length, greaterThanOrEqualTo(8));

        // 2. Retry without editing code -> reuses same key
        repo.failNext = true;
        await tester.tap(find.text('Join group'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 2);
        expect(repo.recordedKeys[1], equals(firstKey));

        // 3. Change code -> discards key and generates fresh key
        await tester.enterText(find.byType(TextFormField), 'ABCD2345');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Join group'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 3);
        expect(repo.recordedKeys[2], isNot(equals(firstKey)));
      },
    );

    testWidgets('fresh key generated after successful accept', (tester) async {
      final repo = _RecordingInvitationsRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(restoredUser: kTestUserNoGroup),
            invitationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const JoinGroupScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), 'HIMA2345');
      await tester.pumpAndSettle();

      // Submit 1 (succeeds)
      await tester.tap(find.text('Join group'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 1);
      final firstKey = repo.recordedKeys[0];
      expect(firstKey, isNotNull);

      // Submit 2 (after successful join)
      await tester.tap(find.text('Join group'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(firstKey)));
    });
  });
}
