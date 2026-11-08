import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_groups_repository.dart';
import 'package:broke_travelers/features/group/presentation/providers/group_providers.dart';
import 'package:broke_travelers/features/group/presentation/screens/group_settings_screen.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('shows prefilled settings and enables save after a change', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAuthOverrides(),
          groupsRepositoryProvider.overrideWithValue(
            MockGroupsRepository(latency: Duration.zero),
          ),
          profileRepositoryProvider.overrideWithValue(
            MockProfileRepository(latency: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const GroupSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Monthly contribution: NPR 700'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Himalayan Crew 2027');
    await tester.pump();
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsOneWidget);
  });
}
