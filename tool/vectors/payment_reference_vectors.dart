import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/payments/data/repositories/mock_payments_repository.dart';
import 'package:broke_travelers/features/payments/domain/payment_reference.dart';
import 'package:broke_travelers/features/payments/domain/payment_submission_exception.dart';
import 'package:broke_travelers/features/payments/domain/payment_validators.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';

Future<Map<String, dynamic>> buildPaymentReferenceVectors() async {
  final cases = <Map<String, dynamic>>[];

  // 1. Normalization cases
  void addNormalizeCase(String name, String input) {
    final normalized = normalizePaymentReference(input);
    cases.add({
      'name': name,
      'input': {'reference': input},
      'expected': {'normalized': normalized},
    });
  }

  addNormalizeCase('normalize_reference_lowercase_to_uppercase', 'nepal-123');
  addNormalizeCase('normalize_reference_strip_whitespace', '  KHA LTI 99 ');
  addNormalizeCase(
    'normalize_reference_strip_hyphens_and_spaces',
    ' es-ew a-1 2 3 ',
  );
  addNormalizeCase('normalize_reference_already_normalized', 'TRX9988');
  addNormalizeCase('normalize_reference_empty', '');

  // 2. Validation per payment method
  void addValidateCase({
    required String name,
    required PaymentMethod method,
    required String? value,
  }) {
    final err = validatePaymentReference(method, value);
    cases.add({
      'name': name,
      'input': {'method': method.name, 'reference': value},
      'expected': {'error': err, 'valid': err == null},
    });
  }

  // Cash allows empty or null
  addValidateCase(
    name: 'validate_cash_null_reference_allowed',
    method: PaymentMethod.cash,
    value: null,
  );
  addValidateCase(
    name: 'validate_cash_empty_reference_allowed',
    method: PaymentMethod.cash,
    value: '',
  );
  addValidateCase(
    name: 'validate_cash_valid_reference_allowed',
    method: PaymentMethod.cash,
    value: 'RCP-1001',
  );
  addValidateCase(
    name: 'validate_cash_invalid_characters_rejected',
    method: PaymentMethod.cash,
    value: 'RCP@1001',
  );

  // Digital / bank methods require non-empty
  addValidateCase(
    name: 'validate_esewa_null_reference_rejected',
    method: PaymentMethod.esewa,
    value: null,
  );
  addValidateCase(
    name: 'validate_esewa_empty_reference_rejected',
    method: PaymentMethod.esewa,
    value: '',
  );
  addValidateCase(
    name: 'validate_bank_transfer_empty_reference_rejected',
    method: PaymentMethod.bankTransfer,
    value: '',
  );
  addValidateCase(
    name: 'validate_esewa_too_short_three_characters',
    method: PaymentMethod.esewa,
    value: 'A12',
  );
  addValidateCase(
    name: 'validate_esewa_minimum_four_characters_allowed',
    method: PaymentMethod.esewa,
    value: 'A123',
  );
  addValidateCase(
    name: 'validate_esewa_maximum_forty_characters_allowed',
    method: PaymentMethod.esewa,
    value: 'A' * 40,
  );
  addValidateCase(
    name: 'validate_esewa_too_long_forty_one_characters',
    method: PaymentMethod.esewa,
    value: 'A' * 41,
  );
  addValidateCase(
    name: 'validate_esewa_allowed_punctuation_symbols',
    method: PaymentMethod.esewa,
    value: 'REF_123/ABC',
  );
  addValidateCase(
    name: 'validate_esewa_disallowed_special_characters',
    method: PaymentMethod.esewa,
    value: 'REF#123@ABC',
  );

  // 3. Method-scoped uniqueness checks via MockPaymentsRepository
  const currentUser = AuthUser(
    id: 'u-demo',
    name: 'Nirvan',
    email: 'nirvan@example.com',
    groupId: 'g1',
  );

  Future<void> addUniquenessCase({
    required String name,
    required PaymentStatus existingStatus,
    required PaymentMethod existingMethod,
    required String existingGroupId,
    required PaymentMethod submissionMethod,
    required String submissionGroupId,
    required String reference,
  }) async {
    final store = MockGroupStore();
    const ledgerEntryId = 'e-existing-sita-sub';

    final existingEntry = MockLedgerEntry(
      id: ledgerEntryId,
      kind: ActivityKind.contribution,
      title: "Sita's contribution",
      occurredAt: DateTime(2026, 11, 1, 10),
      magnitudePaisa: 70000,
      status: existingStatus,
      memberId: 'm2', // Member 2 (Sita)
      paymentMethod: existingMethod,
    );

    // Seed existing submission for Sita in existingGroupId
    store.submissions.add(
      MockPaymentSubmission(
        id: 'sub-existing',
        groupId: existingGroupId,
        ledgerEntryId: ledgerEntryId,
        memberId: 'm2',
        method: existingMethod,
        reference: reference,
        note: null,
        submittedAt: DateTime(2026, 11, 1, 10),
      ),
    );

    // Build group g1 with Nirvan as active member with NO entries in 2026-11 yet
    final baseRoster = [
      MockRosterMember(
        id: 'm1',
        name: 'Nirvan',
        roles: const {GroupRole.owner, GroupRole.treasurer},
        joinedAt: DateTime(2026, 8, 1),
        expectedPaisa: 70000,
        userId: 'u-demo',
      ),
      MockRosterMember(
        id: 'm2',
        name: 'Sita',
        roles: const {GroupRole.member},
        joinedAt: DateTime(2026, 8, 1),
        expectedPaisa: 70000,
      ),
    ];

    store.groups['g1'] = MockGroupData(
      id: 'g1',
      name: 'Himalayan Crew',
      expectedPaisa: 70000,
      dueDay: 5,
      createdAt: DateTime(2026, 8, 1),
      roster: baseRoster,
      entries: existingGroupId == 'g1' ? [existingEntry] : const [],
    );

    // Also seed a separate group g2 if needed
    if (existingGroupId == 'g2' || submissionGroupId == 'g2') {
      store.groups['g2'] = MockGroupData(
        id: 'g2',
        name: 'Second Group',
        expectedPaisa: 70000,
        dueDay: 5,
        createdAt: DateTime(2026, 8, 1),
        roster: baseRoster,
        entries: existingGroupId == 'g2' ? [existingEntry] : const [],
      );
    }

    final repo = MockPaymentsRepository(
      store: store,
      latency: Duration.zero,
      currentUser: () => currentUser,
      now: () => DateTime(2026, 11, 5, 12),
    );

    String? errorCode;
    bool pass = false;

    try {
      await repo.submitPayment(
        groupId: submissionGroupId,
        periodId: '2026-11',
        method: submissionMethod,
        reference: reference,
      );
      pass = true;
    } on PaymentSubmissionException catch (e) {
      errorCode = e.code.name;
      pass = false;
    }

    cases.add({
      'name': name,
      'input': {
        'existingGroupId': existingGroupId,
        'existingMethod': existingMethod.name,
        'existingStatus': existingStatus.name,
        'reference': reference,
        'submissionGroupId': submissionGroupId,
        'submissionMethod': submissionMethod.name,
      },
      'expected': {'error': errorCode, 'pass': pass},
    });
  }

  // Duplicate active (verified) with same method -> duplicateReference
  await addUniquenessCase(
    name: 'uniqueness_duplicate_verified_same_method_rejected',
    existingStatus: PaymentStatus.verified,
    existingMethod: PaymentMethod.esewa,
    existingGroupId: 'g1',
    submissionMethod: PaymentMethod.esewa,
    submissionGroupId: 'g1',
    reference: 'TRX990011',
  );

  // Duplicate active (pending) with same method -> duplicateReference
  await addUniquenessCase(
    name: 'uniqueness_duplicate_pending_same_method_rejected',
    existingStatus: PaymentStatus.pendingVerification,
    existingMethod: PaymentMethod.esewa,
    existingGroupId: 'g1',
    submissionMethod: PaymentMethod.esewa,
    submissionGroupId: 'g1',
    reference: 'TRX990022',
  );

  // Duplicate with rejected previous submission -> allowed!
  await addUniquenessCase(
    name: 'uniqueness_duplicate_rejected_same_method_allowed',
    existingStatus: PaymentStatus.rejected,
    existingMethod: PaymentMethod.esewa,
    existingGroupId: 'g1',
    submissionMethod: PaymentMethod.esewa,
    submissionGroupId: 'g1',
    reference: 'TRX990033',
  );

  // Same reference with different method -> allowed!
  await addUniquenessCase(
    name: 'uniqueness_same_reference_different_method_allowed',
    existingStatus: PaymentStatus.verified,
    existingMethod: PaymentMethod.bankTransfer,
    existingGroupId: 'g1',
    submissionMethod: PaymentMethod.esewa,
    submissionGroupId: 'g1',
    reference: 'TRX990044',
  );

  return {
    'schemaVersion': 1,
    'domain': 'payment_reference',
    'source':
        'lib/features/payments/domain/payment_reference.dart:normalizePaymentReference,lib/features/payments/domain/payment_validators.dart:validatePaymentReference,lib/features/payments/data/repositories/mock_payments_repository.dart:MockPaymentsRepository.submitPayment',
    'cases': cases,
  };
}
