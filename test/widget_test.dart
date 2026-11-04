import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/constants/app_constants.dart';

void main() {
  testWidgets('Broke Travelers initial application shell smoke test', (
    WidgetTester tester,
  ) async {
    // Build our app wrapped in ProviderScope and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: BrokeTravelersApp()));

    // Verify that the application title renders.
    expect(find.text(AppConstants.appName), findsOneWidget);

    // Verify that the group savings target is displayed.
    expect(
      find.text(
        '${AppConstants.currencyCode} ${AppConstants.monthlyGroupTargetNpr}',
      ),
      findsOneWidget,
    );

    // Verify that the tagline renders.
    expect(find.text(AppConstants.appTagline), findsOneWidget);
  });
}
