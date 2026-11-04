import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/core/constants/app_constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Disable HTTP runtime fetching so tests execute reliably offline.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('BrokeTravelersApp mounts and displays app name and tagline', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: BrokeTravelersApp()));
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsAtLeastNWidgets(1));
    expect(find.text(AppConstants.appTagline), findsOneWidget);
  });
}
