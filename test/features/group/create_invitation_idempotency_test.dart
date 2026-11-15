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
  bool failNext = false;
  bool failWithForbidden = false;

  @override
  Future<Invitation> createInvitation({
    required String groupId,
    String? idempotencyKey,
  }) async {
    recordedKeys.add(idempotencyKey);
    if (failNext) {
      failNext = false;
      throw const ApiException(code: 'network_error', message: 'Network error');
    }
    if (failWithForbidden) {
      failWithForbidden = false;
      throw const ApiException(code: 'forbidden', message: 'Forbidden');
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
  group('InvitationsScreen createInvitation Idempotency', () {
    testWidgets('reuses same key on retry after network_error', (tester) async {
      final repo = _RecordingInvitationsRepo();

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

      // 1. First tap fails with network error
      repo.failNext = true;
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 1);
      final firstKey = repo.recordedKeys[0];
      expect(firstKey, isNotNull);
      expect(firstKey!.length, greaterThanOrEqualTo(8));

      // 2. Retry tap reuses the exact same key
      await tester.tap(find.text('Create invitation'));
      await tester.pumpAndSettle();

      expect(repo.recordedKeys.length, 2);
      expect(repo.recordedKeys[1], equals(firstKey));
    });

    testWidgets(
      'generates fresh key on each new tap when previous tap succeeded',
      (tester) async {
        final repo = _RecordingInvitationsRepo();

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

        // Tap 1 (succeeds)
        await tester.tap(find.text('Create invitation'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 1);
        final firstKey = repo.recordedKeys[0];
        expect(firstKey, isNotNull);

        // Tap 2 (succeeds, fresh key)
        await tester.tap(find.text('Create invitation'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 2);
        expect(repo.recordedKeys[1], isNot(equals(firstKey)));
      },
    );

    testWidgets(
      'generates fresh key if previous failure was not network_error',
      (tester) async {
        final repo = _RecordingInvitationsRepo();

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

        // Tap 1 fails with forbidden (non-network error)
        repo.failWithForbidden = true;
        await tester.tap(find.text('Create invitation'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 1);
        final firstKey = repo.recordedKeys[0];
        expect(firstKey, isNotNull);

        // Tap 2 generates a fresh key
        await tester.tap(find.text('Create invitation'));
        await tester.pumpAndSettle();

        expect(repo.recordedKeys.length, 2);
        expect(repo.recordedKeys[1], isNot(equals(firstKey)));
      },
    );
  });
}
