import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/group/domain/entities/group.dart';
import 'package:broke_travelers/features/group/domain/entities/invitation.dart';
import 'package:broke_travelers/features/group/domain/repositories/invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/invitations_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/join_group_screen.dart';

import '../../helpers/test_app.dart';

class _InvalidInvitationRepository implements InvitationsRepository {
  @override
  Future<Group> acceptInvitation({
    required String code,
    String? idempotencyKey,
  }) => Future<Group>.error(
    const InvitationException(InvitationErrorCode.invalidCode),
  );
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

Widget _screen() => ProviderScope(
  overrides: [
    ...testAuthOverrides(restoredUser: kTestUserNoGroup),
    invitationsRepositoryProvider.overrideWithValue(
      _InvalidInvitationRepository(),
    ),
  ],
  child: MaterialApp(theme: AppTheme.light, home: const JoinGroupScreen()),
);

void main() {
  testWidgets('validates and focuses the invitation code field', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await tester.tap(find.text('Join group'));
    await tester.pump();
    expect(find.text('Enter the invitation code'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets(
    'formats lower-case code and presents only the fixed invalid message',
    (tester) async {
      await tester.pumpWidget(_screen());
      await tester.enterText(find.byType(TextFormField), 'hima2345');
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'HIMA-2345',
      );
      await tester.tap(find.text('Join group'));
      await tester.pumpAndSettle();
      expect(
        find.text("This invitation code isn't valid or has expired."),
        findsOneWidget,
      );
    },
  );
}
