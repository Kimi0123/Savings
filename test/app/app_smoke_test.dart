import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';

import 'package:broke_travelers/features/dashboard/data/repositories/mock_dashboard_repository.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/members/presentation/providers/members_providers.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';

import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Disable HTTP runtime fetching so tests execute reliably offline.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'BrokeTravelersApp mounts and renders bottom navigation destinations',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAuthOverrides(),
            dashboardRepositoryProvider.overrideWithValue(
              MockDashboardRepository(latency: Duration.zero),
            ),
            membersRepositoryProvider.overrideWithValue(
              MockMembersRepository(latency: Duration.zero),
            ),
            transactionsRepositoryProvider.overrideWithValue(
              MockTransactionsRepository(latency: Duration.zero),
            ),
            updatesRepositoryProvider.overrideWithValue(
              MockUpdatesRepository(latency: Duration.zero),
            ),
            profileRepositoryProvider.overrideWithValue(
              MockProfileRepository(latency: Duration.zero),
            ),
          ],
          child: const BrokeTravelersApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsWidgets);
      expect(find.text('Members'), findsOneWidget);
      expect(find.text('Activity'), findsOneWidget);
      expect(find.text('Updates'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    },
  );
}
