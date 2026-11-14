import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'registers, creates a group, and retains membership after sign in',
    (tester) async {
      final store = MockGroupStore();
      final auth = MockAuthRepository(latency: Duration.zero, store: store);
      final container = ProviderContainer(
        overrides: [
          mockGroupStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(auth),
          updatesRepositoryProvider.overrideWithValue(
            MockUpdatesRepository(latency: Duration.zero, store: store),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BrokeTravelersApp(),
        ),
      );
      await container
          .read(authControllerProvider.notifier)
          .register(
            name: 'Asha',
            email: 'asha@example.com',
            password: 'Password123',
          );
      await tester.pumpAndSettle();
      expect(find.text('Set up your group'), findsWidgets);
      await tester.tap(find.text('Create a group'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'Pokhara Walkers');
      await tester.enterText(fields.at(1), '450');
      final dueDay = tester.widget<DropdownButton<int>>(
        find.byWidgetPredicate((widget) => widget is DropdownButton<int>),
      );
      dueDay.onChanged!(12);
      await tester.pump();
      await tester.tap(find.text('Create group'));
      await tester.pumpAndSettle();
      expect(find.text('Pokhara Walkers'), findsWidgets);
      expect(find.text('NPR 0'), findsOneWidget);
      await container.read(authControllerProvider.notifier).signOut();
      await container
          .read(authControllerProvider.notifier)
          .signIn(email: 'asha@example.com', password: 'Password123');
      await tester.pumpAndSettle();
      expect(find.text('Pokhara Walkers'), findsWidgets);
    },
  );
}
