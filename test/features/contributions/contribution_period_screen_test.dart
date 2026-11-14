import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/domain/entities/contribution_period.dart';
import 'package:broke_travelers/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/contributions/presentation/screens/contribution_period_screen.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/shared/widgets/app_status_chip.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

import '../../helpers/test_app.dart';
import '../payments/payment_test_support.dart';

const _loadError =
    "We couldn't load contributions. Check your connection and try again.";
const _historyFootnote =
    "Amounts follow the group's current monthly contribution. Payments from members who have since left stay in the group's records.";
const _owner = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);

class _RetryingPeriodRepository implements ContributionsRepository {
  final MockContributionsRepository delegate = MockContributionsRepository(
    latency: Duration.zero,
  );
  int periodCallCount = 0;

  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) => delegate.getPeriods(groupId: groupId);

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async {
    periodCallCount++;
    if (periodCallCount == 1) {
      throw Exception('backend response details');
    }
    return delegate.getPeriod(groupId: groupId, periodId: periodId);
  }
}

class _GroupAccessFailureRepository implements ContributionsRepository {
  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async => throw const GroupAccessException();

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async => throw const GroupAccessException();
}

class _MissingPeriodRepository implements ContributionsRepository {
  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async => const [];

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async => null;
}

Widget _buildPeriodScreen({
  required String periodId,
  ContributionsRepository? repository,
}) => ProviderScope(
  overrides: [
    ...testAuthOverrides(),
    clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
    contributionsRepositoryProvider.overrideWithValue(
      repository ?? MockContributionsRepository(latency: Duration.zero),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    home: ContributionPeriodScreen(periodId: periodId),
  ),
);

Widget _buildOverflowScreen({
  required String periodId,
  required ThemeMode themeMode,
  required Size size,
}) => ProviderScope(
  overrides: [
    ...testAuthOverrides(),
    clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
    contributionsRepositoryProvider.overrideWithValue(
      MockContributionsRepository(latency: Duration.zero),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: themeMode,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(size: size, textScaler: const TextScaler.linear(2)),
        child: ContributionPeriodScreen(periodId: periodId),
      ),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'November detail shows viewer, pending payment, and relative due date',
    (tester) async {
      await tester.pumpWidget(_buildPeriodScreen(periodId: '2026-11'));
      await tester.pumpAndSettle();

      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Nirvan (you)'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Hari'), 200);
      expect(find.text('Hari'), findsOneWidget);
      expect(find.text('NPR 700'), findsWidgets);
      expect(find.text('Not included in verified total'), findsOneWidget);
      expect(find.text('Due 5 Nov 2026 · 1 day overdue'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppStatusChip),
          matching: find.text('Pending verification'),
        ),
        findsNWidgets(2),
      );
      expect(find.text(_historyFootnote), findsOneWidget);
    },
  );

  testWidgets('rejected viewer can submit again from period detail', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    final payment =
        await MockPaymentsRepository(
          latency: Duration.zero,
          store: session.store,
          currentUser: () => session.user,
          now: () => DateTime(2026, 11, 6),
        ).submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.khalti,
          reference: 'KH-778899',
        );
    await MockPaymentsRepository(
      latency: Duration.zero,
      store: session.store,
      currentUser: () => _owner,
      now: () => DateTime(2026, 11, 7),
    ).rejectPayment(
      groupId: 'g1',
      submissionId: payment.id,
      reason: RejectionReason.referenceNotFound,
    );
    final rejectedPeriod = await MockContributionsRepository(
      latency: Duration.zero,
      groups: session.store.groups,
      currentUserId: () => session.user.id,
    ).getPeriod(groupId: 'g1', periodId: '2026-11');
    expect(
      rejectedPeriod!.obligations
          .singleWhere((obligation) => obligation.isCurrentUser)
          .status,
      PaymentStatus.rejected,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAuthOverrides(fixedState: Authenticated(session.user)),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 8)),
          contributionsRepositoryProvider.overrideWithValue(
            MockContributionsRepository(
              latency: Duration.zero,
              groups: session.store.groups,
              currentUserId: () => session.user.id,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ContributionPeriodScreen(periodId: '2026-11'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your last payment was rejected. You can submit again.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Submit payment'), findsOneWidget);
  });

  testWidgets(
    'September detail shows all verified obligations and the footnote',
    (tester) async {
      await tester.pumpWidget(_buildPeriodScreen(periodId: '2026-09'));
      await tester.pumpAndSettle();

      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('Nirvan (you)'), findsOneWidget);
      expect(find.text('Sita'), findsOneWidget);
      expect(find.text('Ram'), findsOneWidget);
      expect(find.text('Hari'), findsOneWidget);
      expect(find.text('Verified'), findsNWidgets(5));
      expect(find.text(_historyFootnote), findsOneWidget);
      expect(find.textContaining('overdue'), findsNothing);
    },
  );

  testWidgets('unknown period displays a friendly not found state', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildPeriodScreen(
        periodId: '2099-01',
        repository: _MissingPeriodRepository(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Period not found'), findsOneWidget);
    expect(find.text('2099-01'), findsNothing);
  });

  testWidgets(
    'fixed detail error retries and does not expose backend details',
    (tester) async {
      final repository = _RetryingPeriodRepository();
      await tester.pumpWidget(
        _buildPeriodScreen(periodId: '2026-11', repository: repository),
      );
      await tester.pumpAndSettle();

      expect(find.text(_loadError), findsOneWidget);
      expect(find.text('backend response details'), findsNothing);
      expect(repository.periodCallCount, 1);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(repository.periodCallCount, 2);
      expect(find.text(_loadError), findsNothing);
      expect(find.text('November 2026'), findsOneWidget);
    },
  );

  testWidgets('GroupAccessException uses the same fixed detail error text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildPeriodScreen(
        periodId: '2026-11',
        repository: _GroupAccessFailureRepository(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(_loadError), findsOneWidget);
    expect(find.text('GroupAccessException'), findsNothing);
  });

  testWidgets(
    'removed member obligations exclude November but retain historical ledger receipts',
    (tester) async {
      final store = MockGroupStore();
      final membersRepository = MockMembersRepository(
        latency: Duration.zero,
        groups: store.groups,
        store: store,
        currentUser: () => _owner,
        currentUserId: () => _owner.id,
        now: () => DateTime(2026, 11, 8),
      );
      await membersRepository.removeMember(groupId: 'g1', memberId: 'm2');
      final contributionsRepository = MockContributionsRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => _owner.id,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(restoredUser: _owner),
            mockGroupStoreProvider.overrideWithValue(store),
            dashboardRepositoryProvider.overrideWithValue(
              MockDashboardRepository(
                latency: Duration.zero,
                groups: store.groups,
                currentUserId: () => _owner.id,
              ),
            ),
            membersRepositoryProvider.overrideWithValue(membersRepository),
            contributionsRepositoryProvider.overrideWithValue(
              contributionsRepository,
            ),
          ],
          child: const BrokeTravelersApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('November 2026 contributions'),
        250,
      );
      await tester.tap(find.text('November 2026 contributions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026'));
      await tester.pumpAndSettle();
      expect(find.text('Member obligations'), findsOneWidget);
      expect(find.text('Expected total'), findsOneWidget);
      expect(find.text('Verified received'), findsOneWidget);
      expect(find.text('NPR 2,100'), findsNWidgets(2));
      expect(find.text('Sita'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('September 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('September 2026'));
      await tester.pumpAndSettle();

      expect(find.text('Sita'), findsOneWidget);
      expect(find.text('Verified'), findsNWidgets(5));
    },
  );

  testWidgets(
    'period detail does not overflow at compact sizes, scale 2, in either theme',
    (tester) async {
      for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
        for (final size in [const Size(360, 640), const Size(320, 568)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await tester.pumpWidget(
            _buildOverflowScreen(
              periodId: '2026-11',
              themeMode: themeMode,
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
