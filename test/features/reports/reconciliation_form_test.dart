import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/reports/data/repositories/mock_reconciliation_repository.dart';
import 'package:broke_travelers/features/reports/presentation/providers/reports_providers.dart';
import 'package:broke_travelers/features/reports/presentation/screens/reconciliation_screen.dart';

const _demo = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);

void main() {
  testWidgets('form live line follows the chosen statement date', (
    tester,
  ) async {
    final store = MockGroupStore();
    const user = _demo;
    final container = ProviderContainer(
      overrides: [
        mockGroupStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(
            latency: Duration.zero,
            store: store,
            restoredUser: user,
          ),
        ),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
        profileRepositoryProvider.overrideWithValue(
          MockProfileRepository(
            latency: Duration.zero,
            groups: store.groups,
            currentUserId: () => user.id,
          ),
        ),
        reconciliationRepositoryProvider.overrideWithValue(
          MockReconciliationRepository(
            latency: Duration.zero,
            store: store,
            currentUser: () => user,
            now: () => DateTime(2026, 11, 6),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ReconciliationScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Record reconciliation'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '5000');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Recorded balance on 6 Nov 2026: NPR 7,300'),
      findsOneWidget,
    );

    await tester.tap(find.text('Statement date'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    await tester.tap(find.text('31'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Recorded balance on 31 Oct 2026: NPR 5,200'),
      findsOneWidget,
    );
    expect(find.textContaining('Difference: -NPR 200'), findsOneWidget);
  });
}
