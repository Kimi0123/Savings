import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/group/domain/entities/group.dart';
import 'package:broke_travelers/features/group/domain/repositories/groups_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/create_group_screen.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';

class _FailingGroupsRepository implements GroupsRepository {
  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) => Future<Group>.error(Exception('unexpected'));
  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) => Future<Group>.error(Exception('unexpected'));

  @override
  Future<Group> getGroup({required String groupId}) =>
      Future<Group>.error(Exception('unexpected'));
}

final _createdGroup = Group(
  id: 'g-created',
  name: 'Pokhara Walkers',
  monthlyContribution: const Money.paisa(45000),
  dueDay: 12,
  createdAt: DateTime(2026, 11, 7),
  memberCount: 1,
);

class _ScriptedGroupsRepository implements GroupsRepository {
  final List<Future<Group> Function()> responses;
  int createCalls = 0;

  _ScriptedGroupsRepository(this.responses);
  @override
  Future<Group> updateGroupSettings({
    required String groupId,
    required String name,
    required int dueDay,
  }) => Future<Group>.error(Exception('unexpected'));

  @override
  Future<Group> createGroup({
    required String name,
    required Money monthlyContribution,
    required int dueDay,
    String? idempotencyKey,
  }) {
    createCalls++;
    return responses.removeAt(0)();
  }

  @override
  Future<Group> getGroup({required String groupId}) =>
      Future<Group>.error(Exception('unexpected'));
}

Widget _screen({
  ThemeData? theme,
  Size size = const Size(390, 844),
  double scale = 1,
  GroupsRepository? repository,
}) => ProviderScope(
  overrides: [
    ...testAuthOverrides(restoredUser: kTestUserNoGroup),
    if (repository != null)
      groupsRepositoryProvider.overrideWithValue(repository),
  ],
  child: MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: const CreateGroupScreen(),
    ),
  ),
);

Widget _failingScreen() => ProviderScope(
  overrides: [
    ...testAuthOverrides(restoredUser: kTestUserNoGroup),
    groupsRepositoryProvider.overrideWithValue(_FailingGroupsRepository()),
  ],
  child: MaterialApp(theme: AppTheme.light, home: const CreateGroupScreen()),
);

void _selectDueDay(WidgetTester tester, int day) {
  final dueDay = tester.widget<DropdownButton<int>>(
    find.byWidgetPredicate((widget) => widget is DropdownButton<int>),
  );
  dueDay.onChanged!(day);
}

Future<void> _fillValidForm(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.first, 'Pokhara Walkers');
  await tester.enterText(fields.at(1), '450');
  _selectDueDay(tester, 12);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('empty submit shows all validation messages', (tester) async {
    await tester.pumpWidget(_screen());
    await tester.tap(find.text('Create group'));
    await tester.pump();
    expect(find.text('Enter a group name'), findsOneWidget);
    expect(find.text('Enter the monthly contribution'), findsOneWidget);
    expect(find.text('Choose a day from 1 to 28'), findsOneWidget);
  });

  testWidgets('invalid contribution receives focus after submit', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Pokhara Walkers');
    _selectDueDay(tester, 12);
    await tester.tap(find.text('Create group'));
    await tester.pump();

    final contributionEditable = find.descendant(
      of: fields.at(1),
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(contributionEditable).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('invalid name receives focus before later invalid fields', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), '450');
    _selectDueDay(tester, 12);
    await tester.tap(find.text('Create group'));
    await tester.pump();

    final nameEditable = find.descendant(
      of: fields.first,
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(nameEditable).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('filters formatted contribution and shows integer preview', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), '1,000');
    expect(tester.widget<TextFormField>(fields.at(1)).controller!.text, '1000');
    await tester.enterText(fields.at(1), '700');
    await tester.pump();
    expect(
      find.text(
        'Monthly target with you alone: NPR 700; it grows as members join.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows fixed error banner for repository failure', (
    tester,
  ) async {
    await tester.pumpWidget(_failingScreen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Pokhara Walkers');
    await tester.enterText(fields.at(1), '450');
    _selectDueDay(tester, 12);
    await tester.pump();
    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();
    expect(
      find.text("We couldn't create your group. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets('done action submits once while creation is in progress', (
    tester,
  ) async {
    final completion = Completer<Group>();
    final repository = _ScriptedGroupsRepository([() => completion.future]);
    await tester.pumpWidget(_screen(repository: repository));
    await _fillValidForm(tester);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(repository.createCalls, 1);
    completion.complete(_createdGroup);
    await tester.pumpAndSettle();
  });

  testWidgets('clears the error banner before a retry succeeds', (
    tester,
  ) async {
    final repository = _ScriptedGroupsRepository([
      () => Future<Group>.error(Exception('unexpected')),
      () => Future<Group>.value(_createdGroup),
    ]);
    await tester.pumpWidget(_screen(repository: repository));
    await _fillValidForm(tester);

    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();
    expect(
      find.text("We couldn't create your group. Please try again."),
      findsOneWidget,
    );
    expect(find.textContaining('unexpected'), findsNothing);

    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();
    expect(repository.createCalls, 2);
    expect(
      find.text("We couldn't create your group. Please try again."),
      findsNothing,
    );
  });

  testWidgets('offers all due-day choices from 1 to 28', (tester) async {
    await tester.pumpWidget(_screen());
    final dueDay = tester.widget<DropdownButton<int>>(
      find.byWidgetPredicate((widget) => widget is DropdownButton<int>),
    );
    expect(
      dueDay.items!.map((item) => item.value),
      List.generate(28, (index) => index + 1),
    );
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    for (final size in [const Size(360, 640), const Size(320, 568)]) {
      testWidgets('has no overflow at ${size.width} wide with large text', (
        tester,
      ) async {
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(_screen(theme: theme, size: size, scale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
