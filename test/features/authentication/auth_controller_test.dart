import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/providers/theme_mode_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/auth_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';

void main() {
  group('AuthController', () {
    test(
      'initial state begins at AuthInitializing and resolves to Unauthenticated',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        // Immediately after read, starts in initializing
        final initialState = container.read(authControllerProvider);
        expect(initialState, equals(const AuthInitializing()));

        // After microtask completion, resolves to Unauthenticated (since no restored user)
        await Future<void>.delayed(Duration.zero);
        final resolvedState = container.read(authControllerProvider);
        expect(resolvedState, equals(const Unauthenticated()));
      },
    );

    test('sign-in success transitions to Authenticated with user', () async {
      final repo = MockAuthRepository(latency: Duration.zero);
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      container.read(authControllerProvider);
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(authControllerProvider),
        equals(const Unauthenticated()),
      );

      await container
          .read(authControllerProvider.notifier)
          .signIn(
            email: MockAuthData.demoUserEmail,
            password: MockAuthData.demoUserPassword,
          );

      final state = container.read(authControllerProvider);
      expect(state, isA<Authenticated>());
      final auth = state as Authenticated;
      expect(auth.user.email, MockAuthData.demoUserEmail);
      expect(auth.user.hasGroup, isTrue);
    });

    test(
      'sign-in failure keeps Unauthenticated state and rethrows AuthException',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        container.read(authControllerProvider);
        await Future<void>.delayed(Duration.zero);

        expect(
          () => container
              .read(authControllerProvider.notifier)
              .signIn(
                email: MockAuthData.demoUserEmail,
                password: 'wrong_password',
              ),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );

        expect(
          container.read(authControllerProvider),
          equals(const Unauthenticated()),
        );
      },
    );

    test('register transitions to Authenticated without group', () async {
      final repo = MockAuthRepository(latency: Duration.zero);
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      container.read(authControllerProvider);
      await Future<void>.delayed(Duration.zero);

      await container
          .read(authControllerProvider.notifier)
          .register(
            name: 'New Person',
            email: 'newperson@example.com',
            password: 'ValidPassword1',
          );

      final state = container.read(authControllerProvider);
      expect(state, isA<Authenticated>());
      final auth = state as Authenticated;
      expect(auth.user.name, 'New Person');
      expect(auth.user.hasGroup, isFalse);
    });

    test(
      'signOut transitions to Unauthenticated and resets user-scoped providers without touching themeMode',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        container.read(authControllerProvider);
        await Future<void>.delayed(Duration.zero);

        // 1. Sign in
        await container
            .read(authControllerProvider.notifier)
            .signIn(
              email: MockAuthData.demoUserEmail,
              password: MockAuthData.demoUserPassword,
            );
        expect(container.read(authControllerProvider), isA<Authenticated>());

        // 2. Modify user-scoped in-memory state
        container.read(readUpdateIdsProvider.notifier).markRead('update-1');
        expect(container.read(readUpdateIdsProvider), contains('update-1'));

        container
            .read(notificationPreferencesProvider.notifier)
            .setAnnouncements(false);
        expect(
          container.read(notificationPreferencesProvider).announcements,
          isFalse,
        );

        container
            .read(activityFilterProvider.notifier)
            .setKind(ActivityKind.contribution);
        expect(
          container.read(activityFilterProvider).kind,
          ActivityKind.contribution,
        );

        // 3. Modify global theme mode
        container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
        expect(container.read(themeModeProvider), ThemeMode.dark);

        // 4. Sign out
        await container.read(authControllerProvider.notifier).signOut();

        // State is unauthenticated
        expect(
          container.read(authControllerProvider),
          equals(const Unauthenticated()),
        );

        // User-scoped providers were reset to defaults
        expect(container.read(readUpdateIdsProvider), isEmpty);
        expect(
          container.read(notificationPreferencesProvider).announcements,
          isTrue,
        );
        expect(container.read(activityFilterProvider).isActive, isFalse);

        // Theme mode was NOT reset
        expect(container.read(themeModeProvider), ThemeMode.dark);
      },
    );

    test(
      'sign out then sign in as a different user resets user-scoped state while keeping theme mode',
      () async {
        final repo = MockAuthRepository(latency: Duration.zero);
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final requireGroupTestProvider = Provider<String>(
          (ref) => requireGroupId(ref),
        );

        container.read(authControllerProvider);
        await Future<void>.delayed(Duration.zero);

        // Sign in as demo user
        await container
            .read(authControllerProvider.notifier)
            .signIn(
              email: MockAuthData.demoUserEmail,
              password: MockAuthData.demoUserPassword,
            );

        expect(container.read(currentUserIdProvider), MockAuthData.demoUserId);
        expect(
          container.read(currentGroupIdProvider),
          MockAuthData.demoUserGroupId,
        );
        expect(
          container.read(requireGroupTestProvider),
          MockAuthData.demoUserGroupId,
        );

        // Mutate user-scoped notifiers
        container.read(readUpdateIdsProvider.notifier).markRead('u1');
        container
            .read(notificationPreferencesProvider.notifier)
            .setAnnouncements(false);
        container
            .read(activityFilterProvider.notifier)
            .setKind(ActivityKind.contribution);
        container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);

        expect(container.read(readUpdateIdsProvider), contains('u1'));
        expect(
          container.read(notificationPreferencesProvider).announcements,
          isFalse,
        );
        expect(container.read(activityFilterProvider).isActive, isTrue);
        expect(container.read(themeModeProvider), ThemeMode.dark);

        // Sign out
        await container.read(authControllerProvider.notifier).signOut();
        expect(container.read(currentUserIdProvider), isNull);
        expect(container.read(currentGroupIdProvider), isNull);
        expect(
          () => container.read(requireGroupTestProvider),
          throwsA(
            isA<ProviderException>().having(
              (e) => e.exception,
              'exception',
              isA<GroupAccessException>(),
            ),
          ),
        );

        // User-scoped notifiers are reset to defaults
        expect(container.read(readUpdateIdsProvider), isEmpty);
        expect(
          container.read(notificationPreferencesProvider).announcements,
          isTrue,
        );
        expect(container.read(activityFilterProvider).isActive, isFalse);
        expect(container.read(themeModeProvider), ThemeMode.dark);

        // Register a new user (different user)
        await container
            .read(authControllerProvider.notifier)
            .register(
              name: 'Second User',
              email: 'second@example.com',
              password: 'Password123',
            );

        expect(container.read(currentUserIdProvider), isNotNull);
        expect(
          container.read(currentUserIdProvider),
          isNot(MockAuthData.demoUserId),
        );
        // User-scoped notifiers remain default/empty for new user
        expect(container.read(readUpdateIdsProvider), isEmpty);
        expect(
          container.read(notificationPreferencesProvider).announcements,
          isTrue,
        );
        expect(container.read(activityFilterProvider).isActive, isFalse);
        // Theme mode is unchanged
        expect(container.read(themeModeProvider), ThemeMode.dark);
      },
    );
  });
}
