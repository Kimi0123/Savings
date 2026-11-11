import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/domain/repositories/members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/repositories/payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

class PaymentTestSession {
  final MockGroupStore store;
  final MockAuthRepository authRepository;
  final AuthUser user;

  const PaymentTestSession({
    required this.store,
    required this.authRepository,
    required this.user,
  });

  List<Override> overrides({
    PaymentsRepository? paymentsRepository,
    ContributionsRepository? contributionsRepository,
    MembersRepository? membersRepository,
  }) => [
    mockGroupStoreProvider.overrideWithValue(store),
    authRepositoryProvider.overrideWithValue(authRepository),
    clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
    dashboardRepositoryProvider.overrideWithValue(
      MockDashboardRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => user.id,
      ),
    ),
    contributionsRepositoryProvider.overrideWithValue(
      contributionsRepository ??
          MockContributionsRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user.id,
          ),
    ),
    membersRepositoryProvider.overrideWithValue(
      membersRepository ??
          MockMembersRepository(
            latency: Duration.zero,
            groups: store.groups,
            store: store,
            currentUser: () => user,
            currentUserId: () => user.id,
            now: () => DateTime(2026, 11, 6),
          ),
    ),
    transactionsRepositoryProvider.overrideWithValue(
      MockTransactionsRepository(
        latency: Duration.zero,
        store: store,
        groups: store.groups,
      ),
    ),
    updatesRepositoryProvider.overrideWithValue(
      MockUpdatesRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => user,
        now: () => DateTime(2026, 11, 6),
      ),
    ),
    profileRepositoryProvider.overrideWithValue(
      MockProfileRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => user.id,
      ),
    ),
    paymentsRepositoryProvider.overrideWithValue(
      paymentsRepository ??
          MockPaymentsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: () => user,
            now: () => DateTime(2026, 11, 6),
          ),
    ),
  ];
}

Future<PaymentTestSession> createDemoPaymentSession() async {
  const owner = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );
  final store = MockGroupStore();
  return PaymentTestSession(
    store: store,
    authRepository: MockAuthRepository(
      latency: Duration.zero,
      restoredUser: owner,
      store: store,
    ),
    user: owner,
  );
}

Future<PaymentTestSession> createPaymentMemberSession() async {
  final store = MockGroupStore();
  final authRepository = MockAuthRepository(
    latency: Duration.zero,
    store: store,
  );
  final registeredUser = await authRepository.register(
    name: 'Member B',
    email: 'member-b@example.com',
    password: 'ValidPassword1',
  );
  await MockInvitationsRepository(
    store: store,
    currentUser: () => registeredUser,
    now: () => DateTime(2026, 11, 6),
    latency: Duration.zero,
  ).acceptInvitation(code: 'HIMA2345');

  await authRepository.signOut();
  final signedInUser = await authRepository.signIn(
    email: 'member-b@example.com',
    password: 'ValidPassword1',
  );
  return PaymentTestSession(
    store: store,
    authRepository: authRepository,
    user: signedInUser,
  );
}
