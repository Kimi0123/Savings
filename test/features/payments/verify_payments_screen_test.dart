import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/app.dart';
import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:broke_travelers/features/dashboard/presentation/screens/home_screen.dart';
import 'package:broke_travelers/features/members/data/repositories/mock_members_repository.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/entities/pending_review.dart';
import 'package:broke_travelers/features/payments/domain/entities/payment_submission.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/features/payments/domain/payment_review_exception.dart';
import 'package:broke_travelers/features/payments/domain/repositories/payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/payments/presentation/screens/verify_payments_screen.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';
import 'payment_test_support.dart';

const _owner = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);
const _accessMessage = "You can't verify payments for this group.";

class _RecordingPaymentsRepository implements PaymentsRepository {
  final PaymentsRepository delegate;
  final Object? verifyError;
  final Completer<void>? verifyGate;
  int verifyCalls = 0;
  int rejectCalls = 0;
  int pendingReviewCalls = 0;

  _RecordingPaymentsRepository(
    this.delegate, {
    this.verifyError,
    this.verifyGate,
  });

  @override
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  }) => delegate.submitPayment(
    groupId: groupId,
    periodId: periodId,
    method: method,
    reference: reference,
    note: note,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<List<PaymentSubmission>> getMyPayments({required String groupId}) =>
      delegate.getMyPayments(groupId: groupId);

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) async {
    pendingReviewCalls++;
    return delegate.getPendingReviews(groupId: groupId);
  }

  @override
  Future<void> verifyPayment({
    required String groupId,
    required String submissionId,
    String? idempotencyKey,
  }) async {
    verifyCalls++;
    await verifyGate?.future;
    if (verifyError != null) throw verifyError!;
    await delegate.verifyPayment(
      groupId: groupId,
      submissionId: submissionId,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<void> rejectPayment({
    required String groupId,
    required String submissionId,
    required RejectionReason reason,
    String? note,
    String? idempotencyKey,
  }) async {
    rejectCalls++;
    await delegate.rejectPayment(
      groupId: groupId,
      submissionId: submissionId,
      reason: reason,
      note: note,
      idempotencyKey: idempotencyKey,
    );
  }
}

class _RetryingPaymentsRepository extends _RecordingPaymentsRepository {
  _RetryingPaymentsRepository(super.delegate);

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) async {
    pendingReviewCalls++;
    if (pendingReviewCalls == 1) throw StateError('sensitive backend details');
    return delegate.getPendingReviews(groupId: groupId);
  }
}

Widget _shellApp(
  PaymentTestSession session, {
  PaymentsRepository? repository,
}) => ProviderScope(
  overrides: session.overrides(paymentsRepository: repository),
  child: const BrokeTravelersApp(),
);

Widget _directScreen(
  PaymentTestSession session, {
  PaymentsRepository? repository,
  ThemeMode themeMode = ThemeMode.light,
  Size? size,
}) => ProviderScope(
  overrides: [
    ...session.overrides(paymentsRepository: repository),
    ...testAuthOverrides(fixedState: Authenticated(session.user)),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: themeMode,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: size ?? MediaQuery.sizeOf(context),
          textScaler: const TextScaler.linear(2),
        ),
        child: const VerifyPaymentsScreen(),
      ),
    ),
  ),
);

Future<void> _openContributions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('November 2026 contributions'),
    250,
  );
  await tester.tap(find.text('November 2026 contributions'));
  await tester.pumpAndSettle();
}

Future<void> _openVerifyPayments(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Verify payments'));
  await tester.tap(find.text('Verify payments'));
  await tester.pumpAndSettle();
}

Future<void> _verifyFirstPayment(WidgetTester tester) async {
  final verifyButton = find.widgetWithText(FilledButton, 'Verify').first;
  await tester.ensureVisible(verifyButton);
  await tester.pumpAndSettle();
  await tester.tap(verifyButton);
  await tester.pumpAndSettle();
  expect(find.text('Verify this payment?'), findsOneWidget);
  expect(
    find.text(
      "Confirm that you received NPR 700 from Hari by Cash. It will be added to the group's verified balance.",
    ),
    findsOneWidget,
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Verify').last);
  await tester.pumpAndSettle();
}

Future<void> _makeTreasurer({
  required MockGroupStore store,
  required String memberId,
  required bool isTreasurer,
}) async {
  await MockMembersRepository(
    latency: Duration.zero,
    groups: store.groups,
    store: store,
    currentUser: () => _owner,
    now: () => DateTime(2026, 11, 9),
  ).setTreasurerRole(
    groupId: 'g1',
    memberId: memberId,
    isTreasurer: isTreasurer,
  );
}

void _addPendingEntry(
  MockGroupStore store, {
  required String id,
  required String memberId,
  required DateTime date,
  String? reference,
  String? note,
}) {
  store.groups['g1']!.entries.add(
    MockLedgerEntry(
      id: id,
      kind: ActivityKind.contribution,
      title: 'Contribution',
      occurredAt: date,
      magnitudePaisa: 70000,
      status: PaymentStatus.pendingVerification,
      memberId: memberId,
      paymentMethod: PaymentMethod.cash,
      note: note,
      periodMonth: DateTime(2026, 11),
    ),
  );
  if (reference != null) {
    store.submissions.add(
      MockPaymentSubmission(
        id: id,
        groupId: 'g1',
        ledgerEntryId: id,
        memberId: memberId,
        method: PaymentMethod.cash,
        reference: reference,
        note: note,
        submittedAt: date,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('shows Hari pending payment and omits the null reference row', (
    tester,
  ) async {
    final session = await createDemoPaymentSession();
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();

    expect(find.text('Hari'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('NPR 700'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('Reference'), findsNothing);
  });

  testWidgets('verification refreshes pending list, Home, and Contributions', (
    tester,
  ) async {
    final session = await createDemoPaymentSession();
    await tester.pumpWidget(_shellApp(session));
    await tester.pumpAndSettle();
    await _openContributions(tester);

    expect(find.text('1 waiting'), findsOneWidget);
    await _openVerifyPayments(tester);
    await _verifyFirstPayment(tester);

    expect(find.text('Payment verified'), findsOneWidget);
    expect(find.text('Nothing to verify'), findsOneWidget);
    final homeTab = find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Home'),
    );
    await tester.tap(homeTab);
    await tester.pumpAndSettle();
    await tester.tap(homeTab);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.drag(
      find.text('November 2026 contributions'),
      const Offset(0, 600),
    );
    await tester.pumpAndSettle();
    final providerContainer = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    );
    expect(
      (await providerContainer.read(
        dashboardSummaryProvider.future,
      )).verifiedBalance,
      Money.rupees(8000),
    );
    await tester.pumpAndSettle();
    expect(find.text('NPR 8,000'), findsOneWidget);
    expect(find.text('No pending payments'), findsOneWidget);

    await _openContributions(tester);
    expect(find.text('4 of 4 members verified'), findsAtLeastNWidgets(1));
  });

  testWidgets(
    'reject flow requires a reason and updates the ledger-backed views',
    (tester) async {
      final session = await createDemoPaymentSession();
      await tester.pumpWidget(_shellApp(session));
      await tester.pumpAndSettle();
      await _openContributions(tester);
      await _openVerifyPayments(tester);

      final rejectButton = find.widgetWithText(OutlinedButton, 'Reject');
      await tester.ensureVisible(rejectButton);
      await tester.tap(rejectButton);
      await tester.pumpAndSettle();
      final reject = find.widgetWithText(FilledButton, 'Reject').last;
      expect(tester.widget<FilledButton>(reject).onPressed, isNull);
      await tester.tap(find.text('Wrong amount'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(reject).onPressed, isNotNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Note (optional)'),
        'Received less than expected',
      );
      await tester.tap(reject);
      await tester.pumpAndSettle();

      expect(find.text('Payment rejected'), findsOneWidget);
      expect(find.text('Nothing to verify'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final homeTab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      );
      await tester.tap(homeTab);
      await tester.pumpAndSettle();
      await tester.tap(homeTab);
      await tester.pumpAndSettle();
      expect(find.text('November 2026 contributions'), findsOneWidget);
      expect(find.byType(HomeScreen), findsOneWidget);
      await tester.drag(
        find.text('November 2026 contributions'),
        const Offset(0, 600),
      );
      await tester.pumpAndSettle();
      expect(find.text('NPR 7,300'), findsOneWidget);
      expect(find.text('No pending payments'), findsOneWidget);

      await _openContributions(tester);
      await tester.ensureVisible(find.text('November 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026'));
      await tester.pumpAndSettle();
      expect(find.text('Rejected'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets('non-treasurer direct route shows fixed access error', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    await tester.pumpWidget(
      _directScreen(
        session,
        size: const Size(360, 640),
        themeMode: ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(_accessMessage), findsOneWidget);
    expect(find.text('Hari'), findsNothing);
    expect(find.text('Verify'), findsNothing);
    expect(find.text('PermissionDeniedException'), findsNothing);
  });

  testWidgets('owner without Treasurer role is denied by the real provider', (
    tester,
  ) async {
    final session = await createDemoPaymentSession();
    await _makeTreasurer(
      store: session.store,
      memberId: 'm2',
      isTreasurer: true,
    );
    await _makeTreasurer(
      store: session.store,
      memberId: 'm1',
      isTreasurer: false,
    );
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();

    expect(find.text(_accessMessage), findsOneWidget);
    expect(find.text('Hari'), findsNothing);
  });

  testWidgets('own submission refusal displays fixed treasurer guidance', (
    tester,
  ) async {
    final session = await createPaymentMemberSession();
    final member = session.user;
    final rosterMember = session.store.groups['g1']!.activeRoster.singleWhere(
      (item) => item.userId == member.id,
    );
    await _makeTreasurer(
      store: session.store,
      memberId: rosterMember.id,
      isTreasurer: true,
    );
    await MockPaymentsRepository(
      latency: Duration.zero,
      store: session.store,
      currentUser: () => member,
      now: () => DateTime(2026, 11, 9),
    ).submitPayment(
      groupId: 'g1',
      periodId: '2026-11',
      method: PaymentMethod.khalti,
      reference: 'KH-112233',
    );
    await tester.pumpWidget(_directScreen(session));
    await tester.pumpAndSettle();

    final memberCard = find.ancestor(
      of: find.text('Member B'),
      matching: find.byType(Card),
    );
    await tester.tap(
      find.descendant(
        of: memberCard.first,
        matching: find.widgetWithText(FilledButton, 'Verify'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Verify').last);
    await tester.pumpAndSettle();

    expect(
      find.text('Another treasurer must review your own payment.'),
      findsOneWidget,
    );
  });

  testWidgets('a failed provider load can be retried without exposing details', (
    tester,
  ) async {
    final session = await createDemoPaymentSession();
    final repository = _RetryingPaymentsRepository(
      MockPaymentsRepository(
        latency: Duration.zero,
        store: session.store,
        currentUser: () => session.user,
      ),
    );
    await tester.pumpWidget(_directScreen(session, repository: repository));
    await tester.pumpAndSettle();

    expect(
      find.text(
        "We couldn't load payments to verify. Check your connection and try again.",
      ),
      findsOneWidget,
    );
    expect(find.textContaining('sensitive backend details'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Hari'), findsOneWidget);
    expect(repository.pendingReviewCalls, 2);
  });

  testWidgets('review failures map to fixed, non-sensitive messages', (
    tester,
  ) async {
    final cases = <(Object, String)>[
      (
        const PaymentReviewException(PaymentReviewErrorCode.alreadyReviewed),
        'This payment has already been reviewed.',
      ),
      (
        const PaymentReviewException(PaymentReviewErrorCode.ownSubmission),
        'Another treasurer must review your own payment.',
      ),
      (
        const PaymentReviewException(PaymentReviewErrorCode.notFound),
        'This payment could not be found.',
      ),
      (
        const PaymentReviewException(PaymentReviewErrorCode.invalidInput),
        'Check the details and try again.',
      ),
      (const PermissionDeniedException(), _accessMessage),
      (const GroupAccessException(), _accessMessage),
      (
        StateError('raw private failure'),
        "We couldn't update this payment. Please try again.",
      ),
    ];

    for (final (error, message) in cases) {
      final session = await createDemoPaymentSession();
      final repository = _RecordingPaymentsRepository(
        MockPaymentsRepository(
          latency: Duration.zero,
          store: session.store,
          currentUser: () => session.user,
        ),
        verifyError: error,
      );
      await tester.pumpWidget(_directScreen(session, repository: repository));
      await tester.pumpAndSettle();
      await _verifyFirstPayment(tester);
      expect(find.text(message), findsOneWidget);
      expect(find.text('raw private failure'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  test(
    'review controller suppresses duplicate in-flight repository calls',
    () async {
      final session = await createDemoPaymentSession();
      final gate = Completer<void>();
      final repository = _RecordingPaymentsRepository(
        MockPaymentsRepository(
          latency: Duration.zero,
          store: session.store,
          currentUser: () => session.user,
        ),
        verifyGate: gate,
      );
      final container = ProviderContainer(
        overrides: [
          ...session.overrides(paymentsRepository: repository),
          ...testAuthOverrides(fixedState: Authenticated(session.user)),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(
        reviewPaymentControllerProvider.notifier,
      );
      final first = controller.verify('e14');
      final second = controller.verify('e14');
      expect(repository.verifyCalls, 1);
      gate.complete();
      await Future.wait([first, second]);
      expect(repository.verifyCalls, 1);
    },
  );

  testWidgets(
    'review actions cannot submit twice while one call is in flight',
    (tester) async {
      final session = await createDemoPaymentSession();
      final gate = Completer<void>();
      final repository = _RecordingPaymentsRepository(
        MockPaymentsRepository(
          latency: Duration.zero,
          store: session.store,
          currentUser: () => session.user,
        ),
        verifyGate: gate,
      );
      await tester.pumpWidget(_directScreen(session, repository: repository));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Verify').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verify').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repository.verifyCalls, 1);

      final hariCard = find.ancestor(
        of: find.text('Hari'),
        matching: find.byType(Card),
      );
      final cardVerify = find.descendant(
        of: hariCard.first,
        matching: find.widgetWithText(FilledButton, 'Verify'),
      );
      expect(tester.widget<FilledButton>(cardVerify).onPressed, isNull);
      await tester.tap(cardVerify);
      await tester.pump();
      expect(repository.verifyCalls, 1);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Payment verified'), findsOneWidget);
      expect(repository.verifyCalls, 1);
    },
  );

  for (final themeMode in ThemeMode.values) {
    for (final size in const [Size(360, 640), Size(320, 568)]) {
      testWidgets(
        'three review cards and dialogs fit at ${size.width} in $themeMode',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final session = await createDemoPaymentSession();
          _addPendingEntry(
            session.store,
            id: 'pending-sita',
            memberId: 'm2',
            date: DateTime(2026, 11, 7),
            reference: 'KHALTI-123456',
            note: 'Additional payment note',
          );
          _addPendingEntry(
            session.store,
            id: 'pending-ram',
            memberId: 'm3',
            date: DateTime(2026, 11, 8),
            reference: 'ESW-123456',
          );
          await tester.pumpWidget(
            _directScreen(session, themeMode: themeMode, size: size),
          );
          await tester.pumpAndSettle();
          expect(find.text('Hari'), findsOneWidget);
          expect(find.text('Sita'), findsOneWidget);
          expect(find.text('Ram'), findsOneWidget);
          expect(tester.takeException(), isNull);

          final verifyButton = find
              .widgetWithText(FilledButton, 'Verify')
              .first;
          await tester.ensureVisible(verifyButton);
          await tester.pumpAndSettle();
          await tester.tap(verifyButton);
          await tester.pumpAndSettle();
          expect(find.text('Verify this payment?'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          final rejectButton = find
              .widgetWithText(OutlinedButton, 'Reject')
              .first;
          await tester.ensureVisible(rejectButton);
          await tester.pumpAndSettle();
          await tester.tap(rejectButton);
          await tester.pumpAndSettle();
          expect(find.text('Reject this payment?'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
