import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/features/dashboard/presentation/screens/home_screen.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/payments/presentation/screens/submit_payment_screen.dart';

import 'payment_test_support.dart';

Widget _app(PaymentTestSession session) => ProviderScope(
  overrides: session.overrides(),
  child: const BrokeTravelersApp(),
);

Finder _homeTab(WidgetTester tester) => find.descendant(
  of: find.byType(NavigationBar),
  matching: find.text('Home'),
);

Future<void> _openSubmitPayment(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('November 2026 contributions'),
    250,
  );
  await tester.tap(find.text('November 2026 contributions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('November 2026'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Submit payment'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'back from submission follows detail, contributions, Home, then exit',
    (tester) async {
      final session = await createPaymentMemberSession();
      await tester.pumpWidget(_app(session));
      await tester.pumpAndSettle();
      await _openSubmitPayment(tester);

      expect(find.byType(SubmitPaymentScreen), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(
        find.text('Your payment is waiting for verification.'),
        findsNothing,
      );
      expect(find.text('Member obligations'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Your contributions'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isFalse);
    },
  );

  testWidgets('re-tapping Home from submission returns to Home root', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(_app(session));
    await tester.pumpAndSettle();
    await _openSubmitPayment(tester);

    await tester.tap(_homeTab(tester));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('November 2026 contributions'), findsOneWidget);
  });

  testWidgets('Contributions My payments row opens the payment history', (
    tester,
  ) async {
    final session = await createDemoPaymentSession();
    await tester.pumpWidget(_app(session));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('November 2026 contributions'),
      250,
    );
    await tester.tap(find.text('November 2026 contributions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My payments'));
    await tester.pumpAndSettle();

    expect(find.text('My payments'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Your contributions'), findsOneWidget);
  });

  testWidgets(
    'Verify payments navigation returns through Contributions to Home root',
    (tester) async {
      final session = await createDemoPaymentSession();
      await tester.pumpWidget(_app(session));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('November 2026 contributions'),
        250,
      );
      await tester.tap(find.text('November 2026 contributions'));
      await tester.pumpAndSettle();

      expect(find.text('Verify payments'), findsOneWidget);
      await tester.tap(find.text('Verify payments'));
      await tester.pumpAndSettle();
      expect(find.text('Verify payments'), findsOneWidget);
      expect(find.text('Hari'), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Your contributions'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(_homeTab(tester));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('November 2026 contributions'), findsOneWidget);
    },
  );

  testWidgets('non-treasurer has no entry and direct route is denied', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(_app(session));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('November 2026 contributions'),
      250,
    );
    await tester.tap(find.text('November 2026 contributions'));
    await tester.pumpAndSettle();
    expect(find.text('Verify payments'), findsNothing);

    final router = GoRouter.of(tester.element(find.text('Your contributions')));
    router.go(RouteNames.verifyPaymentsPath);
    await tester.pumpAndSettle();
    expect(
      find.text("You can't verify payments for this group."),
      findsOneWidget,
    );
    expect(find.text('Hari'), findsNothing);
  });

  testWidgets(
    'owner without Treasurer role has no entry and direct route is denied',
    (tester) async {
      final session = await createDemoPaymentSession();
      final members = MockMembersRepository(
        latency: Duration.zero,
        groups: session.store.groups,
        store: session.store,
        currentUser: () => session.user,
        currentUserId: () => session.user.id,
      );
      await members.setTreasurerRole(
        groupId: 'g1',
        memberId: 'm2',
        isTreasurer: true,
      );
      await members.setTreasurerRole(
        groupId: 'g1',
        memberId: 'm1',
        isTreasurer: false,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [...session.overrides(membersRepository: members)],
          child: const BrokeTravelersApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('November 2026 contributions'),
        250,
      );
      await tester.tap(find.text('November 2026 contributions'));
      await tester.pumpAndSettle();
      expect(find.text('Verify payments'), findsNothing);

      final router = GoRouter.of(
        tester.element(find.text('Your contributions')),
      );
      router.go(RouteNames.verifyPaymentsPath);
      await tester.pumpAndSettle();
      expect(
        find.text("You can't verify payments for this group."),
        findsOneWidget,
      );
      expect(find.text('Hari'), findsNothing);
    },
  );

  testWidgets(
    'verified owner route shows ineligible state and no submit form',
    (tester) async {
      final session = await createDemoPaymentSession();
      await tester.pumpWidget(_app(session));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('November 2026 contributions'),
        250,
      );
      await tester.tap(find.text('November 2026 contributions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026'));
      await tester.pumpAndSettle();
      expect(find.text('Submit payment'), findsNothing);

      final router = GoRouter.of(tester.element(find.text('November 2026')));
      router.go('/home/contributions/2026-11/pay');
      await tester.pumpAndSettle();

      expect(
        find.text("You can't submit a payment for this period."),
        findsOneWidget,
      );
      expect(find.text('Submit for verification'), findsNothing);
    },
  );
}
