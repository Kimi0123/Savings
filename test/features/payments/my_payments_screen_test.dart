import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/providers/mock_group_store_provider.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/entities/pending_review.dart';
import 'package:broke_travelers/features/payments/domain/entities/payment_submission.dart';
import 'package:broke_travelers/features/payments/domain/entities/rejection_reason.dart';
import 'package:broke_travelers/features/payments/domain/repositories/payments_repository.dart';
import 'package:broke_travelers/features/payments/presentation/providers/payments_providers.dart';
import 'package:broke_travelers/features/payments/presentation/screens/my_payments_screen.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';

import '../../helpers/test_app.dart';
import 'payment_test_support.dart';

const _owner = AuthUser(
  id: 'u-demo',
  name: 'Nirvan',
  email: 'nirvan@example.com',
  groupId: 'g1',
);

class _RetryingPaymentsRepository implements PaymentsRepository {
  int calls = 0;
  final PaymentsRepository delegate;

  _RetryingPaymentsRepository(this.delegate);

  @override
  Future<List<PaymentSubmission>> getMyPayments({
    required String groupId,
  }) async {
    calls++;
    if (calls == 1) throw Exception('private repository detail');
    return delegate.getMyPayments(groupId: groupId);
  }

  @override
  Future<PaymentSubmission> submitPayment({
    required String groupId,
    required String periodId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) => throw UnimplementedError();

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

class _EmptyPaymentsRepository implements PaymentsRepository {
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
  }) => throw UnimplementedError();

  @override
  Future<List<PendingPaymentReview>> getPendingReviews({
    required String groupId,
  }) => throw UnimplementedError();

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

Widget _buildScreen({
  required MockGroupStore store,
  required AuthUser user,
  PaymentsRepository? repository,
  ThemeMode themeMode = ThemeMode.light,
  Size? testSize,
  bool largeText = false,
}) => ProviderScope(
  overrides: [
    mockGroupStoreProvider.overrideWithValue(store),
    ...testAuthOverrides(fixedState: Authenticated(user)),
    paymentsRepositoryProvider.overrideWithValue(
      repository ??
          MockPaymentsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: () => user,
            now: () => DateTime(2026, 11, 6),
          ),
    ),
  ],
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
          child: const MyPaymentsScreen(),
        );
      },
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('demo owner sees newest-first verified payment history', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildScreen(store: MockGroupStore(), user: _owner),
    );
    await tester.pumpAndSettle();

    expect(find.text('My payments'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('September 2026'), findsOneWidget);
    expect(find.text('eSewa'), findsWidgets);
    expect(find.text('Verified'), findsNWidgets(3));
    expect(find.textContaining('Ref'), findsNothing);
    expect(
      tester.getTopLeft(find.text('November 2026')).dy,
      lessThan(tester.getTopLeft(find.text('October 2026')).dy),
    );
    expect(
      tester.getTopLeft(find.text('October 2026')).dy,
      lessThan(tester.getTopLeft(find.text('September 2026')).dy),
    );
  });

  testWidgets('member sees a pending payment with its reference masked', (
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
      reference: 'ESW123456',
    );

    await tester.pumpWidget(
      _buildScreen(store: session.store, user: session.user),
    );
    await tester.pumpAndSettle();

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('NPR 700'), findsOneWidget);
    expect(find.text('eSewa'), findsOneWidget);
    expect(find.text('Ref ••••3456'), findsOneWidget);
    expect(find.text('ESW123456'), findsNothing);
    expect(find.text('Pending verification'), findsOneWidget);
  });

  testWidgets('member sees rejection reason and reviewer note', (tester) async {
    final session = await createPaymentMemberSession();
    final payment =
        await MockPaymentsRepository(
          latency: Duration.zero,
          store: session.store,
          currentUser: () => session.user,
          now: () => DateTime(2026, 11, 6),
        ).submitPayment(
          groupId: 'g1',
          periodId: '2026-11',
          method: PaymentMethod.khalti,
          reference: 'KH-778899',
        );
    await MockPaymentsRepository(
      latency: Duration.zero,
      store: session.store,
      currentUser: () => _owner,
      now: () => DateTime(2026, 11, 7),
    ).rejectPayment(
      groupId: 'g1',
      submissionId: payment.id,
      reason: RejectionReason.wrongAmount,
      note: 'Received less than expected',
    );

    await tester.pumpWidget(
      _buildScreen(store: session.store, user: session.user),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rejected: Wrong amount'), findsOneWidget);
    expect(find.text('Received less than expected'), findsOneWidget);
    expect(find.text('Ref ••••8899'), findsOneWidget);
    expect(find.text('KH-778899'), findsNothing);
  });

  testWidgets('fixed error retries through the real payments provider', (
    tester,
  ) async {
    final store = MockGroupStore();
    final repository = _RetryingPaymentsRepository(
      MockPaymentsRepository(
        latency: Duration.zero,
        store: store,
        currentUser: () => _owner,
      ),
    );
    await tester.pumpWidget(
      _buildScreen(store: store, user: _owner, repository: repository),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        "We couldn't load your payments. Check your connection and try again.",
      ),
      findsOneWidget,
    );
    expect(find.text('private repository detail'), findsNothing);
    expect(repository.calls, 1);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(repository.calls, 2);
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('empty state appears when there are no payments', (tester) async {
    await tester.pumpWidget(
      _buildScreen(
        store: MockGroupStore(),
        user: _owner,
        repository: _EmptyPaymentsRepository(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No payments yet'), findsOneWidget);
  });

  for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
    for (final size in [const Size(360, 640), const Size(320, 568)]) {
      testWidgets(
        'payment list fits ${size.width}x${size.height} in $themeMode at 2x text',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildScreen(
              store: MockGroupStore(),
              user: _owner,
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
