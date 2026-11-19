import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/group/domain/entities/group.dart';
import 'package:broke_travelers/features/group/domain/entities/invitation.dart';
import 'package:broke_travelers/features/group/domain/repositories/invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/invitations_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/invitations_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

class _RecordingInvitationsRepo implements InvitationsRepository {
  final List<String?> recordedKeys = [];
  Object? failWith;

  @override
  Future<Invitation> createInvitation({
    required String groupId,
    String? idempotencyKey,
  }) async {
    recordedKeys.add(idempotencyKey);
    if (failWith != null) {
      final error = failWith!;
      failWith = null;
      throw error;
    }
    return Invitation(
      id: 'inv-1',
      groupId: groupId,
      code: 'HIMA2345',
      status: InvitationStatus.pending,
      createdAt: DateTime(2026, 11, 1),
      expiresAt: DateTime(2026, 11, 8),
    );
  }

  @override
  Future<List<Invitation>> getInvitations({required String groupId}) async =>
      [];

  @override
  Future<Group> acceptInvitation({
    required String code,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<void> revokeInvitation({
    required String groupId,
    required String invitationId,
  }) async => throw UnimplementedError();
}

void main() {
  group('InvitationsScreen createInvitation Idempotency Keep/Clear Matrix', () {
    Future<void> pumpInvitations(
      WidgetTester tester,
      _RecordingInvitationsRepo repo,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(),
            invitationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const InvitationsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('network_error keeps key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'network_error',
        message: 'Network error',
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(firstKey));
    });

    testWidgets('502 Bad Gateway keeps key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'bad_gateway',
        message: 'Bad gateway',
        httpStatus: 502,
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(firstKey));
    });

    testWidgets('504 Gateway Timeout keeps key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'gateway_timeout',
        message: 'Gateway timeout',
        httpStatus: 504,
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(firstKey));
    });

    testWidgets('invalid_response keeps key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'invalid_response',
        message: 'Malformed response',
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(firstKey));
    });

    testWidgets('unknown_error keeps key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'unknown_error',
        message: 'Unknown client error',
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(firstKey));
    });

    testWidgets('400 invalid_request clears key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'invalid_request',
        message: 'Invalid request',
        httpStatus: 400,
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(firstKey)));
    });

    testWidgets('403 forbidden clears key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'forbidden',
        message: 'Forbidden',
        httpStatus: 403,
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(firstKey)));
    });

    testWidgets('409 conflict clears key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      repo.failWith = const ApiException(
        code: 'conflict',
        message: 'Conflict',
        httpStatus: 409,
      );
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(firstKey)));
    });

    testWidgets('success clears key', (tester) async {
      final repo = _RecordingInvitationsRepo();
      await pumpInvitations(tester, repo);

      // Tap 1 (succeeds)
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      final firstKey = repo.recordedKeys.single!;

      // Tap 2 (succeeds, fresh key generated)
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], isNot(equals(firstKey)));
    });
  });
}
