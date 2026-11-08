import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/constants/app_constants.dart';
import 'package:broke_travelers/core/providers/theme_mode_provider.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/domain/entities/user_profile.dart';
import 'package:broke_travelers/features/profile/domain/repositories/profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/profile/presentation/screens/profile_screen.dart';

import '../../helpers/test_app.dart';

class _CompleterProfileRepository implements ProfileRepository {
  final completer = Completer<UserProfile>();

  @override
  Future<UserProfile> getProfile({required String groupId}) => completer.future;
}

class _FlakyProfileRepository implements ProfileRepository {
  int callCount = 0;

  @override
  Future<UserProfile> getProfile({required String groupId}) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Network error');
    }
    return MockProfileRepository(
      latency: Duration.zero,
    ).getProfile(groupId: groupId);
  }
}

Widget _buildProfileScreen({
  ProfileRepository? repository,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
  ProviderContainer? container,
}) {
  final widget = MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        textScaler: TextScaler.linear(textScaleFactor),
      ),
      child: const ProfileScreen(),
    ),
  );

  if (container != null) {
    return UncontrolledProviderScope(container: container, child: widget);
  }

  return ProviderScope(
    overrides: [
      ...testAuthOverrides(),
      if (repository != null)
        profileRepositoryProvider.overrideWithValue(repository),
    ],
    child: widget,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ProfileScreen data and header', () {
    testWidgets('renders Nirvan, roles, group, and group card info', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileScreen(
          repository: MockProfileRepository(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();

      // Header card: name, roles, group
      expect(find.text('Nirvan'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Treasurer'), findsOneWidget);
      expect(find.text('Himalayan Crew'), findsOneWidget);

      // Group card: contribution, due date, members, member since
      expect(find.text('Monthly contribution'), findsOneWidget);
      expect(find.text('NPR 700'), findsOneWidget);
      expect(find.text('Due date'), findsOneWidget);
      expect(find.text('5th of each month'), findsOneWidget);
      expect(find.text('Members'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Member since'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);
    });

    testWidgets('shows skeleton while loading', (tester) async {
      final repo = _CompleterProfileRepository();
      await tester.pumpWidget(_buildProfileScreen(repository: repo));
      await tester.pump();

      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Nirvan'), findsNothing);
    });

    testWidgets('shows error state and retry succeeds', (tester) async {
      final repo = _FlakyProfileRepository();
      await tester.pumpWidget(_buildProfileScreen(repository: repo));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "We couldn't load your profile. Check your connection and try again.",
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Nirvan'), findsOneWidget);
    });
  });

  group('ProfileScreen notifications card', () {
    testWidgets('toggles flip and keep state while mounted', (tester) async {
      final container = ProviderContainer(
        overrides: [
          ...testAuthOverrides(),
          profileRepositoryProvider.overrideWithValue(
            MockProfileRepository(latency: Duration.zero),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_buildProfileScreen(container: container));
      await tester.pumpAndSettle();

      // Initial state: all true
      var prefs = container.read(notificationPreferencesProvider);
      expect(prefs.announcements, isTrue);
      expect(prefs.paymentReminders, isTrue);
      expect(prefs.paymentVerification, isTrue);

      // Tap Announcements switch
      final announcements = find.widgetWithText(
        SwitchListTile,
        'Announcements',
      );
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(announcements);
      await tester.pumpAndSettle();

      prefs = container.read(notificationPreferencesProvider);
      expect(prefs.announcements, isFalse);
      expect(prefs.paymentReminders, isTrue);

      // Tap Payment reminders switch
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Payment reminders'),
      );
      await tester.pumpAndSettle();

      prefs = container.read(notificationPreferencesProvider);
      expect(prefs.paymentReminders, isFalse);

      // Tap Payment verification switch
      await tester.drag(find.byType(ListView), const Offset(0, -100));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Payment verification'),
      );
      await tester.pumpAndSettle();

      prefs = container.read(notificationPreferencesProvider);
      expect(prefs.paymentVerification, isFalse);

      // Verify helper text is exact
      expect(
        find.text(
          "Notification preferences aren't saved yet. Changes apply to this session only.",
        ),
        findsOneWidget,
      );
    });
  });

  group('ProfileScreen theme switching and footer (existing)', () {
    testWidgets(
      'ProfileScreen toggles theme mode and displays app footer information',
      (WidgetTester tester) async {
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(),
            profileRepositoryProvider.overrideWithValue(
              MockProfileRepository(latency: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(_buildProfileScreen(container: container));
        await tester.pumpAndSettle();

        // 1. Initial state is ThemeMode.system
        expect(container.read(themeModeProvider), ThemeMode.system);

        // Scroll down so Appearance and footer are in view
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();

        // 2. Tap Light button
        await tester.tap(find.text('Light'));
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.light);

        // 3. Tap Dark button
        await tester.tap(find.text('Dark'));
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.dark);

        // 4. Tap System button
        await tester.tap(find.text('System'));
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.system);

        // 5. Verify footer content
        await tester.drag(find.byType(ListView), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(find.text(AppConstants.appName), findsOneWidget);
        expect(find.text(AppConstants.appTagline), findsOneWidget);
      },
    );
  });

  group('ProfileScreen responsive & overflow', () {
    testWidgets('no overflow at 360x640 at 2.0 text scale — light theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileScreen(
          repository: MockProfileRepository(latency: Duration.zero),
          theme: AppTheme.light,
          textScaleFactor: 2.0,
          surfaceSize: const Size(360, 640),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('no overflow at 360x640 at 2.0 text scale — dark theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildProfileScreen(
          repository: MockProfileRepository(latency: Duration.zero),
          theme: AppTheme.dark,
          textScaleFactor: 2.0,
          surfaceSize: const Size(360, 640),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
