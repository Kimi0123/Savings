import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/group/presentation/screens/create_group_screen.dart';

Widget _screen({
  ThemeData? theme,
  Size size = const Size(390, 844),
  double scale = 1,
}) => ProviderScope(
  child: MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: const CreateGroupScreen(),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('empty submit shows all validation messages', (tester) async {
    await tester.pumpWidget(_screen());
    await tester.tap(find.text('Create group'));
    await tester.pump();
    expect(find.text('Enter a group name'), findsOneWidget);
    expect(find.text('Enter the monthly contribution'), findsOneWidget);
    expect(find.text('Choose a day from 1 to 28'), findsOneWidget);
  });

  testWidgets('filters formatted contribution and shows integer preview', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), '1,000');
    expect(tester.widget<TextFormField>(fields.at(1)).controller!.text, '1000');
    await tester.enterText(fields.at(1), '700');
    await tester.pump();
    expect(
      find.text(
        'Monthly target with you alone: NPR 700; it grows as members join.',
      ),
      findsOneWidget,
    );
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    for (final size in [const Size(360, 640), const Size(320, 568)]) {
      testWidgets('has no overflow at ${size.width} wide with large text', (
        tester,
      ) async {
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(_screen(theme: theme, size: size, scale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
