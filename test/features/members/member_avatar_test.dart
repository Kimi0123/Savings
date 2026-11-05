import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_spacing.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/members/presentation/widgets/member_avatar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('MemberAvatar initials logic', () {
    test('extracts single initial for single name', () {
      expect(MemberAvatar.getInitials('Nirvan'), equals('N'));
      expect(MemberAvatar.getInitials('Sita'), equals('S'));
    });

    test('extracts two initials for multi-part names', () {
      expect(MemberAvatar.getInitials('Sita Rai'), equals('SR'));
      expect(MemberAvatar.getInitials('Ram Bahadur Thapa'), equals('RB'));
    });

    test('handles parentheticals like (you) gracefully', () {
      expect(MemberAvatar.getInitials('Nirvan (you)'), equals('N'));
      expect(MemberAvatar.getInitials('Nirvan Maharjan (you)'), equals('NM'));
    });

    test('is safe for empty and whitespace-only names', () {
      expect(MemberAvatar.getInitials(''), equals(''));
      expect(MemberAvatar.getInitials('   '), equals(''));
      expect(MemberAvatar.getInitials('()'), equals(''));
    });
  });

  group('MemberAvatar widget rendering', () {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      group('in $themeName theme', () {
        testWidgets('renders regular size avatar with initials', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: themeData,
              home: const Scaffold(
                body: Center(
                  child: MemberAvatar(
                    name: 'Sita Rai',
                    size: MemberAvatarSize.regular,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('SR'), findsOneWidget);
          final circleAvatar = tester.widget<CircleAvatar>(
            find.byType(CircleAvatar),
          );
          expect(
            circleAvatar.radius,
            equals(AppSpacing.memberAvatarRadiusRegular),
          );
        });

        testWidgets('renders large size avatar with initials', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: themeData,
              home: const Scaffold(
                body: Center(
                  child: MemberAvatar(
                    name: 'Nirvan',
                    size: MemberAvatarSize.large,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('N'), findsOneWidget);
          final circleAvatar = tester.widget<CircleAvatar>(
            find.byType(CircleAvatar),
          );
          expect(
            circleAvatar.radius,
            equals(AppSpacing.memberAvatarRadiusLarge),
          );
        });

        testWidgets('renders empty string without crash for empty name', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: themeData,
              home: const Scaffold(
                body: Center(child: MemberAvatar(name: '')),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(MemberAvatar), findsOneWidget);
        });
      });
    }
  });
}
