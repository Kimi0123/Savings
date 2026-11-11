# Golden Test Vectors for Backend Parity

This directory contains generator tools to produce deterministic JSON test vectors from the real Dart production domain functions in `lib/`. The sibling backend repository (`broke_travelers_api`) consumes these vectors to prove functional parity across TypeScript implementations.

## How to Regenerate

From the root of the Flutter repository:

```powershell
dart run tool/generate_test_vectors.dart
```

To run the drift test ensuring committed vectors stay in sync with the codebase:

```powershell
flutter test test/vectors/golden_vectors_test.dart
```

## Schema & Rules

Every vector file conforms to `schemaVersion: 1`:

```json
{
  "schemaVersion": 1,
  "domain": "<domain_name>",
  "source": "<comma-separated list of lib/ paths and functions>",
  "cases": [
    {
      "name": "<snake_case_unique_identifier>",
      "input": { ... },
      "expected": { ... }
    }
  ]
}
```

### Determinism Rules
1. **Integer Paisa Only**: Money is strictly formatted as integer paisa (JSON integers). No `double` values are permitted anywhere in the vectors.
2. **Wall-clock Date Representation**: All `DateTime` values are serialized as local wall-clock components:
   ```json
   { "y": 2026, "m": 11, "d": 5, "h": 0, "mi": 0, "s": 0, "ms": 0 }
   ```
   This ensures vectors evaluate identically regardless of local machine time zone or Daylight Saving Time offsets.
3. **Sorted Keys**: All JSON map keys are sorted alphabetically at every level.
4. **Stable Formatting**: Output uses 2-space indentation and exactly one trailing newline.
5. **No Wall-Clock Timestamps**: No generation timestamps, random identifiers, or volatile environment values.
6. **Enums & IDs**: Enums use their Dart `.name` string (e.g. `"contribution"`, `"verified"`, `"eSewa"`, `"open"`). IDs are readable short identifiers.

## Domains Covered

| File | Domain | Production Sources |
|------|--------|-------------------|
| `ledger_math.json` | `ledger_math` | `lib/core/mock/ledger_math.dart:signedPaisa,verifiedBalancePaisa` |
| `due_dates.json` | `due_dates` | `lib/shared/utils/calendar_date_utils.dart:dueDateFor` |
| `obligation_status.json` | `obligation_status` | `lib/core/mock/obligation_status.dart:deriveObligationStatus` |
| `approval_rules.json` | `approval_rules` | `lib/features/approvals/domain/approval_rules.dart:votesNeeded,resolveOpenStatus`, `lib/features/approvals/data/repositories/mock_approvals_repository.dart:MockApprovalsRepository.getApproval` |
| `transaction_validation.json` | `transaction_validation` | `lib/features/transactions/domain/transaction_validators.dart:validateTransactionTitle,validateTransactionNote,validateReversalReason,isRecordableKind`, `lib/features/transactions/data/repositories/mock_transactions_repository.dart:MockTransactionsRepository.recordTransaction` |
| `payment_reference.json` | `payment_reference` | `lib/features/payments/domain/payment_reference.dart:normalizePaymentReference`, `lib/features/payments/domain/payment_validators.dart:validatePaymentReference`, `lib/features/payments/data/repositories/mock_payments_repository.dart:MockPaymentsRepository.submitPayment` |
| `reports.json` | `reports` | `lib/features/reports/domain/report_builders.dart:buildMonthlyReport,buildMemberReport,buildAnnualReport,buildOutflowReport` |
