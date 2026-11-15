import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/profile/data/repositories/mock_profile_repository.dart';
import 'package:broke_travelers/features/profile/presentation/providers/profile_providers.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/domain/entities/transaction_record.dart';
import 'package:broke_travelers/features/transactions/domain/repositories/transactions_repository.dart';
import 'package:broke_travelers/features/transactions/presentation/providers/transactions_providers.dart';
import 'package:broke_travelers/features/transactions/presentation/screens/transaction_detail_screen.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/shared/widgets/app_empty_state.dart';
import 'package:broke_travelers/shared/widgets/app_error_state.dart';

import '../../helpers/test_app.dart';

class _FlakyDetailRepository implements TransactionsRepository {
  int callCount = 0;

  @override
  Future<List<TransactionRecord>> getTransactions({required String groupId}) =>
      MockTransactionsRepository(
        latency: Duration.zero,
      ).getTransactions(groupId: groupId);

  @override
  Future<TransactionRecord?> getTransaction({
    required String groupId,
    required String transactionId,
  }) async {
    callCount++;
    if (callCount == 1) {
      throw Exception('Server unreachable');
    }
    return MockTransactionsRepository(
      latency: Duration.zero,
    ).getTransaction(groupId: groupId, transactionId: transactionId);
  }

  @override
  Future<TransactionRecord> recordTransaction({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required DateTime occurredAt,
    required String title,
    String? note,
    PaymentMethod? method,
    String? idempotencyKey,
  }) => throw UnimplementedError();

  @override
  Future<TransactionRecord> reverseTransaction({
    required String groupId,
    required String transactionId,
    required String reason,
    String? idempotencyKey,
  }) => throw UnimplementedError();
}

Widget _buildDetailScreen({
  required String transactionId,
  TransactionsRepository? repository,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
}) {
  return ProviderScope(
    overrides: [
      ...testAuthOverrides(),
      profileRepositoryProvider.overrideWithValue(
        MockProfileRepository(latency: Duration.zero),
      ),
      if (repository != null)
        transactionsRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: TransactionDetailScreen(transactionId: transactionId),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('TransactionDetailScreen', () {
    testWidgets(
      'renders Hari pending contribution with Pending chip, Cash method, and balance-effect sentence',
      (WidgetTester tester) async {
        final repo = MockTransactionsRepository(latency: Duration.zero);

        await tester.pumpWidget(
          _buildDetailScreen(transactionId: 'e14', repository: repo),
        );
        await tester.pumpAndSettle();

        // Hero card
        expect(find.text('+NPR 700'), findsOneWidget);
        expect(find.text('Pending verification'), findsOneWidget);
        expect(find.text("Hari's contribution"), findsOneWidget);

        // Details card
        expect(find.text('Type'), findsOneWidget);
        expect(find.text('Contribution'), findsOneWidget);
        expect(find.text('Date'), findsOneWidget);
        expect(find.text('4 November 2026'), findsOneWidget);
        expect(find.text('Member'), findsOneWidget);
        expect(find.text('Hari'), findsOneWidget);
        expect(find.text('Payment method'), findsOneWidget);
        expect(find.text('Cash'), findsOneWidget);
        expect(find.text('Transaction ID'), findsOneWidget);
        expect(find.text('e14'), findsOneWidget);

        // Balance effect card
        expect(find.text('Effect on balance'), findsOneWidget);
        expect(
          find.text(
            'Awaiting verification. Not included in the verified balance.',
          ),
          findsOneWidget,
        );

        // Footnote
        expect(
          find.text(
            'Recorded entries are not edited or deleted. Corrections are made by a reversing or adjusting entry.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders expense with negative signed amount, Deducted sentence, and note',
      (WidgetTester tester) async {
        final repo = MockTransactionsRepository(latency: Duration.zero);

        await tester.pumpWidget(
          _buildDetailScreen(transactionId: 'e10', repository: repo),
        );
        await tester.pumpAndSettle();

        // Hero card
        expect(find.text('-NPR 500'), findsOneWidget);
        expect(find.text('Group dinner'), findsOneWidget);

        // Details card
        expect(find.text('Expense'), findsOneWidget);
        expect(find.text('30 October 2026'), findsOneWidget);
        expect(find.text('Note'), findsOneWidget);
        expect(find.text('Monthly group dinner'), findsOneWidget);

        // Balance effect card
        expect(
          find.text('Deducted from the verified balance.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders interest entry with no payment-method row', (
      WidgetTester tester,
    ) async {
      final repo = MockTransactionsRepository(latency: Duration.zero);

      await tester.pumpWidget(
        _buildDetailScreen(transactionId: 'e09', repository: repo),
      );
      await tester.pumpAndSettle();

      expect(find.text('+NPR 100'), findsOneWidget);
      expect(find.text('Interest'), findsOneWidget);
      expect(find.text('Savings account interest'), findsOneWidget);
      expect(find.text('Payment method'), findsNothing);
      expect(find.text('Included in the verified balance.'), findsOneWidget);
    });

    testWidgets('shows AppEmptyState when transaction is not found', (
      WidgetTester tester,
    ) async {
      final repo = MockTransactionsRepository(latency: Duration.zero);

      await tester.pumpWidget(
        _buildDetailScreen(transactionId: 'unknown_id', repository: repo),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('Transaction not found'), findsOneWidget);
      expect(find.text('This transaction could not be found.'), findsOneWidget);
      expect(find.textContaining('unknown_id'), findsNothing);
    });

    testWidgets('shows friendly error and retries on tap', (
      WidgetTester tester,
    ) async {
      final flakyRepo = _FlakyDetailRepository();

      await tester.pumpWidget(
        _buildDetailScreen(transactionId: 'e14', repository: flakyRepo),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(
        find.text(
          "We couldn't load transaction details. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Server unreachable'), findsNothing);

      // Tap "Try again"
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(flakyRepo.callCount, equals(2));
      expect(find.byType(AppErrorState), findsNothing);
      expect(find.text("Hari's contribution"), findsOneWidget);
    });

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final themeData = themeMode == ThemeMode.light
          ? AppTheme.light
          : AppTheme.dark;
      final themeName = themeMode == ThemeMode.light ? 'Light' : 'Dark';

      testWidgets(
        'renders without overflow on 360x640 at 2.0 text scale in $themeName theme',
        (WidgetTester tester) async {
          tester.view.physicalSize = const Size(360 * 3, 640 * 3);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _buildDetailScreen(
              transactionId: 'e14',
              repository: MockTransactionsRepository(latency: Duration.zero),
              theme: themeData,
              textScaleFactor: 2.0,
              surfaceSize: const Size(360, 640),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text("Hari's contribution"), findsOneWidget);
        },
      );
    }
  });
}
