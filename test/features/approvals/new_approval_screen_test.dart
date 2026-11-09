import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/approvals/presentation/screens/new_approval_screen.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('validates required new request fields', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MockGroupStore();
    final repository = MockApprovalsRepository(
      latency: Duration.zero,
      store: store,
      currentUser: () => null,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAuthOverrides(
            fixedState: const Authenticated(kDefaultTestAuthUser),
          ),
          approvalsRepositoryProvider.overrideWithValue(repository),
          dashboardRepositoryProvider.overrideWithValue(
            MockDashboardRepository(
              latency: Duration.zero,
              groups: store.groups,
              currentUserId: () => kDefaultTestAuthUser.id,
            ),
          ),
        ],
        child: const MaterialApp(home: NewApprovalScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit request'));
    await tester.pump();
    expect(find.text('Enter an amount'), findsOneWidget);
    expect(find.text('Title must be 2 to 60 characters'), findsOneWidget);
    expect(find.text('Payee must be 2 to 60 characters'), findsOneWidget);
  });
}
