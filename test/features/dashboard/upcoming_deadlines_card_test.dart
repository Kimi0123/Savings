import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/dashboard/domain/entities/upcoming_deadline.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/upcoming_deadlines_card.dart';

Widget _buildCard({
  required List<UpcomingDeadline> deadlines,
  DateTime? today,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: SingleChildScrollView(
          child: UpcomingDeadlinesCard(deadlines: deadlines, today: today),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final testDeadlines = [
    UpcomingDeadline(
      title: 'November contributions',
      dueDate: DateTime(2026, 11, 5),
      outstandingMemberCount: 1,
    ),
    UpcomingDeadline(
      title: 'December contributions',
      dueDate: DateTime(2026, 12, 5),
      outstandingMemberCount: 0,
    ),
  ];

  group('UpcomingDeadlinesCard', () {
    testWidgets(
      'renders header, deadline titles, formatted dates, and counts',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildCard(deadlines: testDeadlines, today: DateTime(2026, 11, 2)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Upcoming deadlines'), findsOneWidget);
        expect(find.text('November contributions'), findsOneWidget);
        expect(find.text('December contributions'), findsOneWidget);
        expect(find.text('1 outstanding'), findsOneWidget);
        expect(find.text('All paid'), findsOneWidget);
      },
    );

    group('Relative due date formatting for pinned clocks', () {
      testWidgets('formats "Due in 3 days" when reference date is 2026-11-02', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _buildCard(
            deadlines: [
              UpcomingDeadline(
                title: 'November contributions',
                dueDate: DateTime(2026, 11, 5),
                outstandingMemberCount: 1,
              ),
            ],
            today: DateTime(2026, 11, 2),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Due in 3 days'), findsOneWidget);
      });

      testWidgets('formats "Due today" when reference date is 2026-11-05', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _buildCard(
            deadlines: [
              UpcomingDeadline(
                title: 'November contributions',
                dueDate: DateTime(2026, 11, 5),
                outstandingMemberCount: 1,
              ),
            ],
            today: DateTime(2026, 11, 5),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Due today'), findsOneWidget);
      });

      testWidgets(
        'formats "2 days overdue" when reference date is 2026-11-07',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            _buildCard(
              deadlines: [
                UpcomingDeadline(
                  title: 'November contributions',
                  dueDate: DateTime(2026, 11, 5),
                  outstandingMemberCount: 1,
                ),
              ],
              today: DateTime(2026, 11, 7),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.textContaining('2 days overdue'), findsOneWidget);
        },
      );
    });

    testWidgets(
      'renders "No upcoming deadlines" when deadlines list is empty',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildCard(deadlines: const [], today: DateTime(2026, 11, 2)),
        );
        await tester.pumpAndSettle();

        expect(find.text('No upcoming deadlines'), findsOneWidget);
      },
    );

    group('Scale Safety', () {
      for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
        final theme = themeMode == ThemeMode.light
            ? AppTheme.light
            : AppTheme.dark;
        final name = themeMode == ThemeMode.light ? 'Light' : 'Dark';

        testWidgets(
          'renders without overflow at 360 width and 2.0 text scale in $name theme',
          (WidgetTester tester) async {
            tester.view.physicalSize = const Size(360, 640);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              _buildCard(
                deadlines: testDeadlines,
                today: DateTime(2026, 11, 2),
                theme: theme,
                textScaleFactor: 2.0,
                surfaceSize: const Size(360, 640),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Upcoming deadlines'), findsOneWidget);
            expect(find.text('November contributions'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });
  });
}
