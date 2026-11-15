import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/clock_provider.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/contributions/data/repositories/mock_contributions_repository.dart';
import 'package:broke_travelers/features/contributions/domain/entities/contribution_period.dart';
import 'package:broke_travelers/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:broke_travelers/features/contributions/presentation/providers/contributions_providers.dart';
import 'package:broke_travelers/features/group/data/repositories/mock_invitations_repository.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/entities/pending_review.dart';
import 'package:broke_travelers/features/payments/domain/entities/payment_submission.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/features/payments/domain/payment_submission_exception.dart';
import 'package:broke_travelers/features/payments/domain/repositories/payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/payments/presentation/screens/submit_payment_screen.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';
import 'payment_test_support.dart';

const _loadError =
    "We couldn't load this period. Check your connection and try again.";
const _owner = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);

class _PaymentStub implements PaymentsRepository {
  int submitCalls = 0;
  final Object? error;
  final Completer<void>? gate;

  _PaymentStub({this.error, this.gate});

  @override
  Future<List<PaymentSubmission>> getMyPayments({
    required String groupId,
  }) async => const [];

  @override
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  }) async {
    submitCalls++;
    await gate?.future;
    if (error != null) throw error!;
    return PaymentSubmission(
      id: 'test-payment',
      periodMonth: DateTime(2026, 11),
      amount: Money.rupees(700),
      method: method,
      reference: reference,
      note: note,
      submittedAt: DateTime(2026, 11, 6),
      status: PaymentStatus.pendingVerification,
    );
  }

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) async => const [];

  @override
  Future<void> verifyPayment({
    required String groupId,
    required String submissionId,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<void> rejectPayment({
    required String groupId,
    required String submissionId,
    required RejectionReason reason,
    String? note,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

class _RetryingContributionRepository implements ContributionsRepository {
  final MockContributionsRepository delegate;
  int calls = 0;

  _RetryingContributionRepository(MockGroupStore store, String userId)
    : delegate = MockContributionsRepository(
        latency: Duration.zero,
        groups: store.groups,
        currentUserId: () => userId,
      );

  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) => delegate.getPeriods(groupId: groupId);

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async {
    calls++;
    if (calls == 1) throw Exception('private period response');
    return delegate.getPeriod(groupId: groupId, periodId: periodId);
  }
}

class _MissingContributionRepository implements ContributionsRepository {
  @override
  Future<List<ContributionPeriodSummary>> getPeriods({
    required String groupId,
  }) async => const [];

  @override
  Future<ContributionPeriodDetail?> getPeriod({
    required String groupId,
    required String periodId,
  }) async => null;
}

List<Override> _directOverrides(
  PaymentTestSession session, {
  PaymentsRepository? paymentsRepository,
  ContributionsRepository? contributionsRepository,
}) => [
  mockGroupStoreProvider.overrideWithValue(session.store),
  ...testAuthOverrides(fixedState: Authenticated(session.user)),
  clockProvider.overrideWithValue(() => DateTime(2026, 11, 6)),
  contributionsRepositoryProvider.overrideWithValue(
    contributionsRepository ??
        MockContributionsRepository(
          latency: Duration.zero,
          groups: session.store.groups,
          currentUserId: () => session.user.id,
        ),
  ),
  paymentsRepositoryProvider.overrideWithValue(
    paymentsRepository ??
        MockPaymentsRepository(
          latency: Duration.zero,
          store: session.store,
          currentUser: () => session.user,
          now: () => DateTime(2026, 11, 6),
        ),
  ),
];

Widget _directScreen(
  PaymentTestSession session, {
  PaymentsRepository? paymentsRepository,
  ContributionsRepository? contributionsRepository,
  ThemeMode themeMode = ThemeMode.light,
  Size? testSize,
  bool largeText = false,
}) => ProviderScope(
  overrides: _directOverrides(
    session,
    paymentsRepository: paymentsRepository,
    contributionsRepository: contributionsRepository,
  ),
  child: MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: themeMode,
    home: Builder(
      builder: (context) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            size: testSize ?? media.size,
            textScaler: largeText
                ? const TextScaler.linear(2)
                : media.textScaler,
          ),
          child: const SubmitPaymentScreen(periodId: '2026-11'),
        );
      },
    ),
  ),
);

Widget _app(
  PaymentTestSession session, {
  PaymentsRepository? paymentsRepository,
}) => ProviderScope(
  overrides: session.overrides(paymentsRepository: paymentsRepository),
  child: const BrokeTravelersApp(),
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

Future<void> _tapSubmit(WidgetTester tester) async {
  final button = find.text('Submit for verification');
  await tester.ensureVisible(button);
  await tester.tap(button);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('empty reference validates and focuses the reference field', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();

    expect(find.text('NPR 700'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Amount'), findsNothing);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.text('Enter the payment reference'), findsOneWidget);
    final referenceInput = tester.widget<EditableText>(
      find.byType(EditableText).first,
    );
    expect(referenceInput.focusNode.hasFocus, isTrue);
  });

  testWidgets('cash hides the reference field and makes it optional', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('payment-reference')), findsNothing);
    expect(find.text('Optional for cash'), findsOneWidget);
  });

  testWidgets('invalid reference characters show the domain validation', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('payment-reference')),
      'bad!',
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.text('Use 4 to 40 letters, numbers, - _ or /'), findsOneWidget);
  });

  testWidgets('successful submission refreshes period and Home totals', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(_app(session));
    await tester.pumpAndSettle();
    await _openSubmitPayment(tester);

    expect(find.text('Amount'), findsOneWidget);
    expect(find.text('NPR 700'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.enterText(
      find.byKey(const ValueKey('payment-reference')),
      'ESW123456',
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.text('Payment submitted for verification'), findsOneWidget);
    expect(
      find.text('Your payment is waiting for verification.'),
      findsOneWidget,
    );
    expect(find.text('Submit payment'), findsNothing);
    expect(
      session.store.groups['g1']!.entries.last.status,
      PaymentStatus.pendingVerification,
    );

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('November 2026 contributions'),
      250,
    );
    await tester.drag(
      find.text('November 2026 contributions'),
      const Offset(0, 600),
    );
    await tester.pumpAndSettle();
    expect(find.text('NPR 7,300'), findsOneWidget);
    expect(find.text('Pending verification: NPR 1,400'), findsOneWidget);
  });

  testWidgets('duplicate reference from another member shows a safe banner', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await MockPaymentsRepository(
      latency: Duration.zero,
      store: session.store,
      currentUser: () => session.user,
      now: () => DateTime(2026, 11, 6),
    ).submitPayment(
      groupId: 'g1',
      periodId: '2026-11',
      method: PaymentMethod.esewa,
      reference: 'SHARED123',
    );
    final ownerInvitations = MockInvitationsRepository(
      store: session.store,
      currentUser: () => _owner,
      now: () => DateTime(2026, 11, 6),
      codeGenerator: () => 'ZXCV6789',
      latency: Duration.zero,
    );
    final invitation = await ownerInvitations.createInvitation(groupId: 'g1');
    const secondMember = AuthUser(
      id: 'u-second',
      name: 'Member C',
      email: 'member-c@example.com',
      groupId: null,
    );
    await MockInvitationsRepository(
      store: session.store,
      currentUser: () => secondMember,
      now: () => DateTime(2026, 11, 6),
      latency: Duration.zero,
    ).acceptInvitation(code: invitation.code);
    final secondSession = PaymentTestSession(
      store: session.store,
      authRepository: session.authRepository,
      user: secondMember.copyWith(groupId: 'g1'),
    );
    await tester.pumpWidget(_directScreen(secondSession));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('payment-reference')),
      'SHARED123',
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('This reference has already been used for another payment.'),
      findsOneWidget,
    );
  });

  final errorMessages = <PaymentSubmissionErrorCode, String>{
    PaymentSubmissionErrorCode.notObligated:
        "You can't submit a payment for this period.",
    PaymentSubmissionErrorCode.periodNotOpen:
        "You can't submit a payment for this period.",
    PaymentSubmissionErrorCode.alreadySubmitted:
        'A payment for this period has already been submitted.',
    PaymentSubmissionErrorCode.duplicateReference:
        'This reference has already been used for another payment.',
    PaymentSubmissionErrorCode.invalidInput:
        'Check the payment details and try again.',
  };
  for (final entry in errorMessages.entries) {
    testWidgets('maps ${entry.key.name} to a fixed error message', (
      tester,
    ) async {
      final session = await createPaymentMemberSession();
      await tester.pumpWidget(
        _directScreen(
          session,
          paymentsRepository: _PaymentStub(
            error: PaymentSubmissionException(entry.key),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payment-reference')),
        'VALID123',
      );
      await _tapSubmit(tester);
      await tester.pumpAndSettle();

      expect(find.text(entry.value), findsOneWidget);
      expect(find.text(entry.key.name), findsNothing);
    });
  }

  testWidgets('GroupAccessException maps to its fixed error message', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(
      _directScreen(
        session,
        paymentsRepository: _PaymentStub(error: const GroupAccessException()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('payment-reference')),
      'VALID123',
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(
      find.text("You can't submit payments for this group."),
      findsOneWidget,
    );
  });

  testWidgets(
    'double tap during submission issues exactly one repository call',
    (tester) async {
      final session = await createPaymentMemberSession();
      final gate = Completer<void>();
      final repository = _PaymentStub(
        gate: gate,
        error: const PaymentSubmissionException(
          PaymentSubmissionErrorCode.alreadySubmitted,
        ),
      );
      await tester.pumpWidget(
        _directScreen(session, paymentsRepository: repository),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payment-reference')),
        'VALID123',
      );
      final submit = find.text('Submit for verification');
      await tester.ensureVisible(submit);
      final submitPosition = tester.getCenter(submit);
      await tester.tapAt(submitPosition);
      await tester.pump();
      await tester.tapAt(submitPosition);
      await tester.pump();
      expect(repository.submitCalls, 1);
      gate.complete();
      await tester.pumpAndSettle();
      expect(repository.submitCalls, 1);
    },
  );

  testWidgets('period load error is friendly and retries successfully', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    final repository = _RetryingContributionRepository(
      session.store,
      session.user.id,
    );
    await tester.pumpWidget(
      _directScreen(session, contributionsRepository: repository),
    );
    await tester.pumpAndSettle();

    expect(find.text(_loadError), findsOneWidget);
    expect(find.text('private period response'), findsNothing);
    expect(repository.calls, 1);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('unknown period displays a friendly not found state', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(
      ProviderScope(
        overrides: _directOverrides(
          session,
          contributionsRepository: _MissingContributionRepository(),
        ),
        child: const MaterialApp(
          home: SubmitPaymentScreen(periodId: '2026-11'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Period not found'), findsOneWidget);
  });

  testWidgets('verified owner is ineligible and sees no form', (tester) async {
    final session = await createDemoPaymentSession();
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();

    expect(
      find.text("You can't submit a payment for this period."),
      findsOneWidget,
    );
    expect(find.text('Submit for verification'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
  });

  for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
    for (final size in [const Size(360, 640), const Size(320, 568)]) {
      testWidgets(
        'submission form fits ${size.width}x${size.height} in $themeMode at 2x text',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = await createPaymentMemberSession();
          await tester.pumpWidget(
            _directScreen(
              session,
              themeMode: themeMode,
              testSize: size,
              largeText: true,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
