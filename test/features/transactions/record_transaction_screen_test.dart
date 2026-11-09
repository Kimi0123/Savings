import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/domain/entities/user_profile.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/screens/record_transaction_screen.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const owner = AuthUser(
    id: MockAuthData.demoUserId,
    name: MockAuthData.demoUserName,
    email: MockAuthData.demoUserEmail,
    groupId: 'g1',
  );
  Future<ProviderContainer> containerFor(
    MockGroupStore store,
    AuthUser user,
  ) async {
    late ProviderContainer container;
    container = ProviderContainer(
      overrides: [
        mockGroupStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(latency: Duration.zero, restoredUser: user),
        ),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
        dashboardRepositoryProvider.overrideWithValue(
          MockDashboardRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user.id,
          ),
        ),
        profileRepositoryProvider.overrideWithValue(
          MockProfileRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user.id,
          ),
        ),
        transactionsRepositoryProvider.overrideWithValue(
          MockTransactionsRepository(
            latency: Duration.zero,
            store: store,
            groups: store.groups,
            currentUser: () => user,
            now: () => DateTime(2026, 11, 20),
          ),
        ),
      ],
    );
    container.read(authControllerProvider);
    return container;
  }

  Widget app(ProviderContainer container) {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/activity/record'),
              child: const Text('Open record'),
            ),
          ),
        ),
        GoRoute(
          path: '/activity/record',
          builder: (context, state) => const RecordTransactionScreen(),
        ),
      ],
    );
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
  }

  testWidgets('validates, previews balance, and records interest', (
    tester,
  ) async {
    final store = MockGroupStore();
    final container = await containerFor(store, owner);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.tap(find.text('Open record'));
    await tester.pumpAndSettle();

    expect(find.text('Current verified balance: NPR 7,300'), findsOneWidget);
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Record transaction'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Record transaction'));
    await tester.pump();
    expect(find.text('Enter an amount'), findsOneWidget);
    expect(find.text('Enter a title'), findsOneWidget);
    expect(tester.binding.focusManager.primaryFocus, isNotNull);

    await tester.enterText(find.byType(TextFormField).at(0), '100.50');
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Savings interest',
    );
    await tester.pump();
    expect(find.text('Balance after: NPR 7,400.50'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Record transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Transaction recorded'), findsOneWidget);
    expect(store.groups['g1']!.entries.last.title, 'Savings interest');
    expect(store.groups['g1']!.entries.last.magnitudePaisa, 10050);
  });

  testWidgets('shows expense warning and denies non-treasurer access', (
    tester,
  ) async {
    final store = MockGroupStore();
    final container = await containerFor(store, owner);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.tap(find.text('Open record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense'));
    await tester.enterText(find.byType(TextFormField).at(0), '10000');
    await tester.pump();
    expect(
      find.text('This is more than the verified balance.'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileProvider.overrideWithValue(
            // ignore: prefer_const_constructors
            AsyncData(
              UserProfile(
                name: 'Sita',
                roles: {GroupRole.member},
                groupName: 'Himalayan Crew',
                monthlyContribution: const Money.paisa(70000),
                dueDay: 5,
                memberCount: 4,
                memberSince: DateTime(2026, 9, 1),
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: RecordTransactionScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text("You can't record transactions for this group."),
      findsOneWidget,
    );
    expect(find.text('Amount'), findsNothing);
  });

  testWidgets('does not allow invalid rupee precision or zero', (tester) async {
    final store = MockGroupStore();
    final container = await containerFor(store, owner);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.tap(find.text('Open record'));
    await tester.pumpAndSettle();
    final amount = find.byType(TextFormField).at(0);
    await tester.enterText(amount, '100.505');
    expect(find.text('100.505'), findsNothing);
    await tester.enterText(amount, '0');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Record transaction'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Record transaction'));
    await tester.pump();
    expect(find.text('Enter an amount above 0'), findsOneWidget);
  });
}
