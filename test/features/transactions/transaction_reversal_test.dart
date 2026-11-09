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
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/features/transactions/presentation/screens/transaction_detail_screen.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('reverses an expense and exposes the relationship', (
    tester,
  ) async {
    final store = MockGroupStore();
    const owner = AuthUser(
      id: MockAuthData.demoUserId,
      name: MockAuthData.demoUserName,
      email: MockAuthData.demoUserEmail,
      groupId: 'g1',
    );
    final transactionRepository = MockTransactionsRepository(
      latency: Duration.zero,
      store: store,
      groups: store.groups,
      currentUser: () => owner,
      now: () => DateTime(2026, 11, 20),
    );
    final expense = await transactionRepository.recordTransaction(
      groupId: 'g1',
      kind: ActivityKind.expense,
      amount: Money.rupees(1200),
      occurredAt: DateTime(2026, 11, 19),
      title: 'Office supplies',
    );

    final container = ProviderContainer(
      overrides: [
        mockGroupStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(latency: Duration.zero, restoredUser: owner),
        ),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
        dashboardRepositoryProvider.overrideWithValue(
          MockDashboardRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => owner.id,
          ),
        ),
        profileRepositoryProvider.overrideWithValue(
          MockProfileRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => owner.id,
          ),
        ),
        transactionsRepositoryProvider.overrideWithValue(transactionRepository),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/activity/${expense.id}'),
              child: const Text('Open expense'),
            ),
          ),
        ),
        GoRoute(
          path: '/activity/:transactionId',
          builder: (context, state) => TransactionDetailScreen(
            transactionId: state.pathParameters['transactionId']!,
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.tap(find.text('Open expense'));
    await tester.pumpAndSettle();
    expect(find.text('-NPR 1,200'), findsOneWidget);

    await tester.ensureVisible(find.text('Reverse this transaction'));
    await tester.tap(find.text('Reverse this transaction'));
    await tester.pumpAndSettle();
    expect(find.text('Reverse this transaction?'), findsOneWidget);
    final reverseButton = find.widgetWithText(FilledButton, 'Reverse');
    expect(tester.widget<FilledButton>(reverseButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Corrected');
    await tester.pump();
    expect(tester.widget<FilledButton>(reverseButton).onPressed, isNotNull);
    await tester.tap(reverseButton);
    await tester.pumpAndSettle();

    expect(find.text('Transaction reversed'), findsOneWidget);
    expect(find.text('Reversed'), findsOneWidget);
    expect(find.textContaining('Reversed by:'), findsOneWidget);
    expect(find.text('Reverse this transaction'), findsNothing);
    expect(
      store.groups['g1']!.entries.any(
        (entry) => entry.reversesEntryId == expense.id,
      ),
      isTrue,
    );
  });
}
