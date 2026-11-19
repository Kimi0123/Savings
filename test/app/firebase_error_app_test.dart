import 'package:broke_travelers/app/bootstrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FirebaseErrorApp', () {
    testWidgets(
      'shows fixed user-friendly message and retry button without raw error text',
      (tester) async {
        await tester.pumpWidget(
          FirebaseErrorApp(
            initializeFirebase: () async =>
                throw Exception('raw_internal_credential_leak_error_12345'),
          ),
        );
        await tester.pumpAndSettle();

        // Fixed exact text from requirement
        expect(
          find.text(
            'The app is not configured correctly. Please reinstall or contact support.',
          ),
          findsOneWidget,
        );

        // Icon + label
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
        expect(find.text('Configuration Error'), findsOneWidget);

        // Retry button >= 48dp
        expect(find.text('Retry'), findsOneWidget);
        final buttonSize = tester.getSize(find.byType(FilledButton));
        expect(buttonSize.height, greaterThanOrEqualTo(48.0));

        // Never displays raw error or exception
        expect(
          find.textContaining('raw_internal_credential_leak_error_12345'),
          findsNothing,
        );
        expect(find.textContaining('Exception'), findsNothing);
      },
    );

    testWidgets(
      'retry succeeds on second attempt and transitions in place without recursion',
      (tester) async {
        var attempts = 1; // Attempt 1 failed during initial bootstrap

        await tester.pumpWidget(
          FirebaseErrorApp(
            initializeFirebase: () async {
              attempts++;
              // Attempt 2 succeeds
            },
            appBuilder: (context) => const MaterialApp(
              home: Scaffold(
                body: Center(child: Text('App Initialized Successfully')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially on error screen
        expect(
          find.text(
            'The app is not configured correctly. Please reinstall or contact support.',
          ),
          findsOneWidget,
        );
        expect(find.text('App Initialized Successfully'), findsNothing);

        // Tap Retry
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(attempts, 2);
        expect(find.text('App Initialized Successfully'), findsOneWidget);
        expect(
          find.text(
            'The app is not configured correctly. Please reinstall or contact support.',
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'retry fails again: stays on error screen, never falls back to mocks',
      (tester) async {
        var attempts = 0;

        await tester.pumpWidget(
          FirebaseErrorApp(
            initializeFirebase: () async {
              attempts++;
              throw Exception('Persistent Firebase network error');
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'The app is not configured correctly. Please reinstall or contact support.',
          ),
          findsOneWidget,
        );

        // Tap Retry
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(attempts, 1);
        // Still on error screen with retry button available
        expect(
          find.text(
            'The app is not configured correctly. Please reinstall or contact support.',
          ),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsOneWidget);
        expect(
          find.textContaining('Persistent Firebase network error'),
          findsNothing,
        );
      },
    );

    group('Screen matrix layout safety', () {
      final themes = [
        (name: 'Light', mode: ThemeMode.light),
        (name: 'Dark', mode: ThemeMode.dark),
      ];

      final surfaces = [
        (name: '320x568', size: const Size(320, 568)),
        (name: '360x640', size: const Size(360, 640)),
      ];

      for (final theme in themes) {
        for (final surface in surfaces) {
          testWidgets(
            '${theme.name} | ${surface.name} | text scale 2.0 has no overflow',
            (tester) async {
              tester.view.physicalSize =
                  surface.size * tester.view.devicePixelRatio;
              addTearDown(tester.view.resetPhysicalSize);
              tester.platformDispatcher.textScaleFactorTestValue = 2.0;
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );

              await tester.pumpWidget(
                FirebaseErrorApp(
                  themeMode: theme.mode,
                  initializeFirebase: () async => throw Exception('fail'),
                ),
              );
              await tester.pumpAndSettle();

              expect(tester.takeException(), isNull);
              expect(
                find.text(
                  'The app is not configured correctly. Please reinstall or contact support.',
                ),
                findsOneWidget,
              );
              expect(find.text('Retry'), findsOneWidget);
            },
          );
        }
      }
    });
  });
}
