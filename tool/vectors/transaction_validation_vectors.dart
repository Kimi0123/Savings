import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/transactions/data/repositories/mock_transactions_repository.dart';
import 'package:broke_travelers/features/transactions/domain/transaction_recording_exception.dart';
import 'package:broke_travelers/features/transactions/domain/transaction_validators.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/models/money.dart';

import 'date_serialization.dart';

Future<Map<String, dynamic>> buildTransactionValidationVectors() async {
  final cases = <Map<String, dynamic>>[];

  final fixedNow = DateTime(2026, 11, 15, 12, 0, 0);
  const currentUser = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  Future<void> addRecordCase({
    required String name,
    required ActivityKind kind,
    required int amountPaisa,
    required DateTime occurredAt,
    required String title,
    String? note,
  }) async {
    final store = MockGroupStore();
    final repo = MockTransactionsRepository(
      store: store,
      latency: Duration.zero,
      currentUser: () => currentUser,
      now: () => fixedNow,
    );

    String? errorCode;
    bool pass = false;

    try {
      await repo.recordTransaction(
        groupId: 'g1',
        kind: kind,
        amount: Money.paisa(amountPaisa),
        occurredAt: occurredAt,
        title: title,
        note: note,
      );
      pass = true;
    } on TransactionRecordingException catch (e) {
      errorCode = e.code.name;
      pass = false;
    }

    cases.add({
      'name': name,
      'input': {
        'amountPaisa': amountPaisa,
        'kind': kind.name,
        'note': note,
        'now': dateTimeToMap(fixedNow),
        'occurredAt': dateTimeToMap(occurredAt),
        'title': title,
      },
      'expected': {'error': errorCode, 'pass': pass},
    });
  }

  // 1. Amount boundary checks
  await addRecordCase(
    name: 'record_amount_zero_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 0,
    occurredAt: fixedNow,
    title: 'Zero amount',
  );
  await addRecordCase(
    name: 'record_amount_negative_rejected',
    kind: ActivityKind.expense,
    amountPaisa: -100,
    occurredAt: fixedNow,
    title: 'Negative amount',
  );
  await addRecordCase(
    name: 'record_amount_one_paisa_minimum_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 1,
    occurredAt: fixedNow,
    title: 'One paisa test',
  );
  await addRecordCase(
    name: 'record_amount_one_billion_paisa_maximum_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 1000000000,
    occurredAt: fixedNow,
    title: 'One billion paisa max test',
  );
  await addRecordCase(
    name: 'record_amount_max_plus_one_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 1000000001,
    occurredAt: fixedNow,
    title: 'Exceeds maximum',
  );

  // 2. Date boundary checks
  await addRecordCase(
    name: 'record_date_future_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 10000,
    occurredAt: fixedNow.add(const Duration(seconds: 1)),
    title: 'Future date transaction',
  );
  await addRecordCase(
    name: 'record_date_exactly_now_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 10000,
    occurredAt: fixedNow,
    title: 'Current date transaction',
  );
  await addRecordCase(
    name: 'record_date_older_than_366_days_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 10000,
    occurredAt: fixedNow.subtract(const Duration(days: 366, seconds: 1)),
    title: 'Too old transaction',
  );
  await addRecordCase(
    name: 'record_date_exactly_366_days_boundary_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 10000,
    occurredAt: fixedNow.subtract(const Duration(days: 366)),
    title: 'Exact 366 day boundary',
  );

  // 3. Activity kind checks
  await addRecordCase(
    name: 'record_kind_expense_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Valid expense',
  );
  await addRecordCase(
    name: 'record_kind_interest_allowed',
    kind: ActivityKind.interest,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Valid interest',
  );
  await addRecordCase(
    name: 'record_kind_contribution_rejected_not_recordable',
    kind: ActivityKind.contribution,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Direct contribution',
  );
  await addRecordCase(
    name: 'record_kind_withdrawal_rejected_not_recordable',
    kind: ActivityKind.withdrawal,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Direct withdrawal',
  );

  // 4. Title boundaries
  await addRecordCase(
    name: 'record_title_empty_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: '',
  );
  await addRecordCase(
    name: 'record_title_one_character_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'A',
  );
  await addRecordCase(
    name: 'record_title_two_characters_minimum_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'AB',
  );
  await addRecordCase(
    name: 'record_title_sixty_characters_maximum_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'T' * 60,
  );
  await addRecordCase(
    name: 'record_title_sixty_one_characters_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'T' * 61,
  );

  // 5. Note boundaries
  await addRecordCase(
    name: 'record_note_null_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Note test null',
    note: null,
  );
  await addRecordCase(
    name: 'record_note_empty_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Note test empty',
    note: '',
  );
  await addRecordCase(
    name: 'record_note_two_hundred_characters_maximum_allowed',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Note test 200',
    note: 'N' * 200,
  );
  await addRecordCase(
    name: 'record_note_two_hundred_one_characters_rejected',
    kind: ActivityKind.expense,
    amountPaisa: 5000,
    occurredAt: fixedNow,
    title: 'Note test 201',
    note: 'N' * 201,
  );

  // 6. Direct Reversal Reason validator checks
  void addReversalReasonCase(String name, String? reason) {
    final err = validateReversalReason(reason);
    cases.add({
      'name': name,
      'input': {'reason': reason},
      'expected': {'error': err, 'pass': err == null},
    });
  }

  addReversalReasonCase('reversal_reason_empty', '');
  addReversalReasonCase('reversal_reason_two_chars_rejected', 'AB');
  addReversalReasonCase('reversal_reason_three_chars_minimum_allowed', 'ABC');
  addReversalReasonCase(
    'reversal_reason_two_hundred_chars_maximum_allowed',
    'R' * 200,
  );
  addReversalReasonCase(
    'reversal_reason_two_hundred_one_chars_rejected',
    'R' * 201,
  );

  return {
    'schemaVersion': 1,
    'domain': 'transaction_validation',
    'source':
        'lib/features/transactions/domain/transaction_validators.dart:validateTransactionTitle,validateTransactionNote,validateReversalReason,isRecordableKind,lib/features/transactions/data/repositories/mock_transactions_repository.dart:MockTransactionsRepository.recordTransaction',
    'cases': cases,
  };
}
