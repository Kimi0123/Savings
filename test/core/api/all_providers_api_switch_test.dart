/// Final guard test verifying that all repository providers switch
/// between Mock and API implementations depending on [apiEnabledProvider].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/features/approvals/data/repositories/api_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/authentication/data/repositories/api_auth_repository.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/contributions/data/repositories/api_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/api_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/api_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/api_invitations_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/providers/invitations_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/api_members_repository.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/api_updates_repository.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/payments/data/repositories/api_payments_repository.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/api_profile_repository.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/reports/data/repositories/api_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/data/repositories/api_reports_repository.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reports_repository.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/api_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

void main() {
  group('All repository providers — Mock mode (apiEnabled = false)', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(
        overrides: [apiConfigProvider.overrideWithValue(ApiConfig.forTest(''))],
      );
    });

    tearDown(() => container.dispose());

    test('apiEnabledProvider evaluates to false', () {
      expect(container.read(apiEnabledProvider), isFalse);
    });

    test('authRepositoryProvider resolves to MockAuthRepository', () {
      expect(container.read(authRepositoryProvider), isA<MockAuthRepository>());
    });

    test('groupsRepositoryProvider resolves to MockGroupsRepository', () {
      expect(
        container.read(groupsRepositoryProvider),
        isA<MockGroupsRepository>(),
      );
    });

    test('membersRepositoryProvider resolves to MockMembersRepository', () {
      expect(
        container.read(membersRepositoryProvider),
        isA<MockMembersRepository>(),
      );
    });

    test(
      'invitationsRepositoryProvider resolves to MockInvitationsRepository',
      () {
        expect(
          container.read(invitationsRepositoryProvider),
          isA<MockInvitationsRepository>(),
        );
      },
    );

    test(
      'contributionsRepositoryProvider resolves to MockContributionsRepository',
      () {
        expect(
          container.read(contributionsRepositoryProvider),
          isA<MockContributionsRepository>(),
        );
      },
    );

    test('paymentsRepositoryProvider resolves to MockPaymentsRepository', () {
      expect(
        container.read(paymentsRepositoryProvider),
        isA<MockPaymentsRepository>(),
      );
    });

    test(
      'transactionsRepositoryProvider resolves to MockTransactionsRepository',
      () {
        expect(
          container.read(transactionsRepositoryProvider),
          isA<MockTransactionsRepository>(),
        );
      },
    );

    test('approvalsRepositoryProvider resolves to MockApprovalsRepository', () {
      expect(
        container.read(approvalsRepositoryProvider),
        isA<MockApprovalsRepository>(),
      );
    });

    test(
      'reconciliationRepositoryProvider resolves to MockReconciliationRepository',
      () {
        expect(
          container.read(reconciliationRepositoryProvider),
          isA<MockReconciliationRepository>(),
        );
      },
    );

    test('reportsRepositoryProvider resolves to MockReportsRepository', () {
      expect(
        container.read(reportsRepositoryProvider),
        isA<MockReportsRepository>(),
      );
    });

    test('dashboardRepositoryProvider resolves to MockDashboardRepository', () {
      expect(
        container.read(dashboardRepositoryProvider),
        isA<MockDashboardRepository>(),
      );
    });

    test('updatesRepositoryProvider resolves to MockUpdatesRepository', () {
      expect(
        container.read(updatesRepositoryProvider),
        isA<MockUpdatesRepository>(),
      );
    });

    test('profileRepositoryProvider resolves to MockProfileRepository', () {
      expect(
        container.read(profileRepositoryProvider),
        isA<MockProfileRepository>(),
      );
    });
  });

  group('All repository providers — API mode (apiEnabled = true)', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(
        overrides: [
          apiConfigProvider.overrideWithValue(
            ApiConfig.forTest('https://api.example.com/v1'),
          ),
        ],
      );
    });

    tearDown(() => container.dispose());

    test('apiEnabledProvider evaluates to true', () {
      expect(container.read(apiEnabledProvider), isTrue);
    });

    test('authRepositoryProvider resolves to ApiAuthRepository', () {
      expect(container.read(authRepositoryProvider), isA<ApiAuthRepository>());
    });

    test('groupsRepositoryProvider resolves to ApiGroupsRepository', () {
      expect(
        container.read(groupsRepositoryProvider),
        isA<ApiGroupsRepository>(),
      );
    });

    test('membersRepositoryProvider resolves to ApiMembersRepository', () {
      expect(
        container.read(membersRepositoryProvider),
        isA<ApiMembersRepository>(),
      );
    });

    test(
      'invitationsRepositoryProvider resolves to ApiInvitationsRepository',
      () {
        expect(
          container.read(invitationsRepositoryProvider),
          isA<ApiInvitationsRepository>(),
        );
      },
    );

    test(
      'contributionsRepositoryProvider resolves to ApiContributionsRepository',
      () {
        expect(
          container.read(contributionsRepositoryProvider),
          isA<ApiContributionsRepository>(),
        );
      },
    );

    test('paymentsRepositoryProvider resolves to ApiPaymentsRepository', () {
      expect(
        container.read(paymentsRepositoryProvider),
        isA<ApiPaymentsRepository>(),
      );
    });

    test(
      'transactionsRepositoryProvider resolves to ApiTransactionsRepository',
      () {
        expect(
          container.read(transactionsRepositoryProvider),
          isA<ApiTransactionsRepository>(),
        );
      },
    );

    test('approvalsRepositoryProvider resolves to ApiApprovalsRepository', () {
      expect(
        container.read(approvalsRepositoryProvider),
        isA<ApiApprovalsRepository>(),
      );
    });

    test(
      'reconciliationRepositoryProvider resolves to ApiReconciliationRepository',
      () {
        expect(
          container.read(reconciliationRepositoryProvider),
          isA<ApiReconciliationRepository>(),
        );
      },
    );

    test('reportsRepositoryProvider resolves to ApiReportsRepository', () {
      expect(
        container.read(reportsRepositoryProvider),
        isA<ApiReportsRepository>(),
      );
    });

    test('dashboardRepositoryProvider resolves to ApiDashboardRepository', () {
      expect(
        container.read(dashboardRepositoryProvider),
        isA<ApiDashboardRepository>(),
      );
    });

    test('updatesRepositoryProvider resolves to ApiUpdatesRepository', () {
      expect(
        container.read(updatesRepositoryProvider),
        isA<ApiUpdatesRepository>(),
      );
    });

    test('profileRepositoryProvider resolves to ApiProfileRepository', () {
      expect(
        container.read(profileRepositoryProvider),
        isA<ApiProfileRepository>(),
      );
    });
  });
}
