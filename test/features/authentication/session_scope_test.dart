import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/providers/theme_mode_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';

class _SwitchingAuthController extends AuthController {
  _SwitchingAuthController(this.initial);
  final AuthState initial;
  @override
  AuthState build() => initial;
  void switchUser(AuthUser user) => state = Authenticated(user);
}

void main() {
  test(
    'group-scoped providers refetch when the session group changes',
    () async {
      final g2 = MockGroupData(
        id: 'g2',
        name: 'Second Crew',
        expectedPaisa: 50000,
        dueDay: 12,
        createdAt: DateTime(2026, 10, 1),
        entries: const [],
        roster: [
          MockRosterMember(
            id: 'g2m1',
            name: 'Asha',
            roles: const {},
            joinedAt: DateTime(2026, 10, 1),
            isCurrentUser: true,
            expectedPaisa: 50000,
          ),
        ],
      );
      final groups = {...kMockGroups, 'g2': g2};
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(
            () => _SwitchingAuthController(
              const Authenticated(
                AuthUser(
                  id: 'u1',
                  name: 'Nirvan',
                  email: 'n@example.com',
                  groupId: 'g1',
                ),
              ),
            ),
          ),
          dashboardRepositoryProvider.overrideWithValue(
            MockDashboardRepository(latency: Duration.zero, groups: groups),
          ),
          membersRepositoryProvider.overrideWithValue(
            MockMembersRepository(latency: Duration.zero, groups: groups),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(
        (await container.read(
          dashboardSummaryProvider.future,
        )).verifiedBalance.paisa,
        730000,
      );
      expect((await container.read(membersProvider.future)).length, 4);
      (container.read(authControllerProvider.notifier)
              as _SwitchingAuthController)
          .switchUser(
            const AuthUser(
              id: 'u2',
              name: 'Asha',
              email: 'a@example.com',
              groupId: 'g2',
            ),
          );
      expect(
        (await container.read(
          dashboardSummaryProvider.future,
        )).verifiedBalance.paisa,
        0,
      );
      expect(
        (await container.read(
          membersProvider.future,
        )).map((member) => member.id),
        ['g2m1'],
      );
    },
  );

  test(
    'sign-out and a different registration reset session state but retain theme',
    () async {
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(latency: Duration.zero),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(authControllerProvider);
      await Future<void>.delayed(Duration.zero);
      await container
          .read(authControllerProvider.notifier)
          .signIn(
            email: MockAuthData.demoUserEmail,
            password: MockAuthData.demoUserPassword,
          );
      container.read(readUpdateIdsProvider.notifier).markRead('u1');
      container
          .read(notificationPreferencesProvider.notifier)
          .setAnnouncements(false);
      container
          .read(activityFilterProvider.notifier)
          .setKind(ActivityKind.contribution);
      container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
      await container.read(authControllerProvider.notifier).signOut();
      await container
          .read(authControllerProvider.notifier)
          .register(
            name: 'Second',
            email: 'second@example.com',
            password: 'Password123',
          );
      expect(container.read(readUpdateIdsProvider), isEmpty);
      expect(
        container.read(notificationPreferencesProvider).announcements,
        isTrue,
      );
      expect(container.read(activityFilterProvider).isActive, isFalse);
      expect(container.read(themeModeProvider), ThemeMode.dark);
    },
  );
}
