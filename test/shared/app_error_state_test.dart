import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/shared/widgets/app_error_state.dart';

void main() {
  group('AppErrorState', () {
    testWidgets(
      'displays error message, headline, and calls onRetry when tapped',
      (WidgetTester tester) async {
        bool retried = false;
        const testMessage =
            "We couldn't load your group's data. Check your connection and try again.";

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: AppErrorState(
                message: testMessage,
                onRetry: () => retried = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify headline, message and retry button
        expect(find.text('Something went wrong'), findsOneWidget);
        expect(find.text(testMessage), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);

        // Verify tapping button triggers onRetry
        expect(retried, isFalse);
        await tester.tap(find.text('Try again'));
        await tester.pump();
        expect(retried, isTrue);
      },
    );
  });
}
