# Financial Logic Audit and Hardening Plan

Audit conducted on branch `phase-4-financial-logic` across domain, data, and presentation layers.

## 1. Money Representation & Operations
- **Integer Paisa**: Stored strictly as 64-bit signed `int` (`Money.paisa` in `lib/shared/models/money.dart`). Domain, data, and mock models contain zero `double` types.
- **Parsing & Formatting**: `parseRupeesInput` (`lib/shared/models/money_parser.dart`) parses strings with integer-only arithmetic, rejecting non-digits, `<= 0`, and `> 10,000,000` NPR (`1,000,000,000` paisa). Formatting handled by `Money.formattedRupees` and `Money.signedRupees`.
- **Rounding & Overflow**: 64-bit signed integers eliminate overflow for realistic balances ($< 9.22 \times 10^{16}$ NPR). Division touching money is restricted to:
  - Double division (display only):
    1. `lib/features/dashboard/presentation/widgets/savings_growth_chart.dart:38,80`: `verifiedBalanceAtMonthEnd.paisa / 100.0`, `computeMaxY`.
    2. `lib/features/reports/presentation/screens/annual_report_screen.dart:30,50`: `closing.paisa / 100.0`, `_annualMaxY`.
    3. `lib/features/dashboard/presentation/widgets/contribution_progress_card.dart:31`: `verifiedThisPeriod.paisa / monthlyTarget.paisa`.
    4. `lib/features/contributions/presentation/screens/contributions_screen.dart:250`: `verifiedReceived.paisa / expectedTotal.paisa`.
  - Integer division `~/`:
    1. `lib/shared/models/money.dart:79`: `absPaisa ~/ 100` (rupee formatting).
    2. `lib/features/approvals/domain/approval_rules.dart:3`: `eligible ~/ 2 + 1` (voting threshold).
    3. `lib/features/reports/presentation/screens/annual_report_screen.dart:49`: `(maxPaisa * 15 + 99) ~/ 100` (chart ceiling).
- **Signed Values**: Negative amounts use `Money(-paisa)`. In `signedPaisa` (`lib/core/mock/ledger_math.dart:18`), expense and withdrawal invert sign; reversals flip the entry's base effect.

## 2. Ledger Invariants & Immutability
- **Posting**: `postVerifiedEntry` (`lib/core/mock/ledger_posting.dart:12`) validates non-negative balance (`balance + effect >= 0`), generates unique `tx-N` IDs, and appends `MockAuditEntry`.
- **Immutability Violation**: `MockPaymentsRepository._applyReview` (`lib/features/payments/data/repositories/mock_payments_repository.dart:163`) mutates entry status in-place (`access.group.entries[index] = entry.copyWith(status: status)`), bypassing `postVerifiedEntry`. Unverified and rejected payments occupy ledger entries.
- **Reversals**: `MockTransactionsRepository.reverseTransaction` (`lib/features/transactions/data/repositories/mock_transactions_repository.dart:280`) posts a linked entry (`reversesEntryId: original.id`) with inverted sign. Original is unchanged. Only `expense` and `interest` support reversal; `contribution` and `withdrawal` lack reversal mechanisms.
- **Idempotency**: `MockTransactionsRepository.recordTransaction` lacks idempotency deduplication; retries post duplicate transactions. Approval execution is protected by `MockApprovalStatus.executed`.
- **Ordering & Timestamps**: `MockLedgerEntry` has only `occurredAt`, lacking `postedAt`/`createdAt`. `postVerifiedEntry` records `occurredAt` as audit timestamp (`at: occurredAt`), backdating audit logs for historical entries.

## 3. Balance and Obligation Derivation
- **Verified Balance**: Derived from `signedPaisa` on entries where `status == PaymentStatus.verified`. Pending payments are strictly excluded.
- **Duplicated Cumulative Summation**: Iterative summation loops are duplicated in 4 places:
  1. `lib/features/dashboard/data/repositories/mock_dashboard_repository.dart:45`
  2. `lib/features/reports/domain/report_builders.dart:27` (`balanceAsOf`)
  3. `lib/features/reports/data/repositories/mock_reconciliation_repository.dart:18` (`_balance`)
  4. `lib/core/mock/ledger_posting.dart:41`
- **Obligation Status Divergence**:
  - Canonical: `deriveObligationStatus` (`lib/core/mock/obligation_status.dart:14`) sorts by `occurredAt` descending to find the latest submission status.
  - Duplication/Divergence: `_statusFor` in `lib/features/reports/domain/report_builders.dart:49` evaluates priority with `any()` (`verified` > `pending` > `rejected`), ignoring submission order.

## 4. Transaction Validation & Rules
- **Amount & Date Limits**: `parseRupeesInput` and `MockTransactionsRepository.recordTransaction` (`lib/features/transactions/data/repositories/mock_transactions_repository.dart:193`) enforce amounts $> 0$ and $\le 10,000,000$ NPR, and reject future dates or dates $> 366$ days past. Tested in `record_transaction_test.dart`.
- **Duplicate References**: `MockPaymentsRepository.submitPayment` (`lib/features/payments/data/repositories/mock_payments_repository.dart:348`) checks normalized reference uniqueness across active group entries. Tested in `submit_payment_test.dart`.
- **Role & Separation of Duties**:
  - Payment verification restricted to Treasurer (`mock_payments_repository.dart:131`).
  - Treasurer cannot review own submission when another treasurer exists (`mock_payments_repository.dart:140`).
  - Approval execution restricted to Treasurer (`mock_approvals_repository.dart:389`); treasurer cannot execute own request if another exists (`:403`).
  - Request creator cannot vote on own request (`mock_approvals_repository.dart:303`).
- **Approval vs Execution**: Approvals only transition request state; execution independently invokes `postVerifiedEntry` (`mock_approvals_repository.dart:413`). Tested in `mock_approvals_repository_test.dart`.

## 5. Interest & Period Logic
- **Interest**: No automatic rate calculation or compound accrual exists. Treasurers manually record verified bank interest entries (`mock_transactions_repository.dart:205`).
- **Period & Due Day**: Monthly periods span from month start to next month start. Due date constructed via `DateTime(month.year, month.month, group.dueDay)` (`lib/features/contributions/data/repositories/mock_contributions_repository.dart:151`).
- **Calendar Edge Cases**: Group setup restricts `dueDay` to 1..28 (`validateDueDay` in `lib/features/group/domain/group_validators.dart:31`). However, if `dueDay > 28` is loaded, Dart's `DateTime` constructor rolls over (e.g. Feb 31 $\to$ Mar 3) without clamping.
- **Clock & Timezone**: Time sources inject `now` via `clockProvider`. However, all timestamps use local `DateTime` without timezone offsets or explicit Nepal Standard Time (UTC+05:45) normalization.

## 6. Test Coverage Assessment
- **Domain Unit Tests Exist**:
  - `test/core/ledger_posting_test.dart`: balance checks and audit logging.
  - `test/core/ledger_math_test.dart`: sign rules and reversal math.
  - `test/core/obligation_status_test.dart`: chronological obligation resolution.
  - `test/features/transactions/record_transaction_test.dart`: validation, boundaries, roles.
  - `test/features/transactions/transaction_reversal_test.dart`: reversal checks and immutability.
  - `test/features/payments/payment_review_test.dart`: verification roles and separation of duties.
  - `test/features/approvals/mock_approvals_repository_test.dart`: voting, quorum, execution rules.
- **Coverage Gaps (Tested Only in UI/E2E or Untested)**:
  - Divergent obligation resolution in `report_builders.dart` (`_statusFor`) is untested against `deriveObligationStatus`.
  - Lack of unit tests for month rollover if `dueDay > 28`.
  - No unit tests for idempotency on network retry or double submission.

## 7. Ledger-Readiness for Phase 5 Backend
- **Missing Domain Fields**:
  - `createdAt` / `postedAt` on `MockLedgerEntry` (currently only client `occurredAt`).
  - Client-supplied `idempotencyKey` on transaction recordings, payment submissions, and approval executions.
  - `version` / `etag` on `Group` and `LedgerEntry` for optimistic concurrency control.
  - Monotonic `sequenceNumber` on ledger entries for gap-free audit log ordering.
  - Explicit `currency` code field on entries (currently implicit NPR / paisa).
  - Separation of unverified payment submissions from posted ledger entries.

## Prioritized Findings

| ID | Severity | Finding | Proposed Fix | Est. Size |
|---|---|---|---|---|
| FIN-1 | HIGH | In-place status mutation of ledger entries on payment review (`mock_payments_repository.dart:163`) | Separate pending payment submissions from posted ledger entries; post to ledger via `postVerifiedEntry` only upon verification | M |
| FIN-2 | HIGH | Divergent obligation status logic in `report_builders.dart:49` (`_statusFor`) vs `deriveObligationStatus` | Unify report obligation derivation with canonical `deriveObligationStatus` | S |
| FIN-3 | HIGH | Lack of idempotency keys on financial write operations (`recordTransaction`, `submitPayment`) | Add optional `idempotencyKey` parameter and deduplication check in repositories | M |
| FIN-4 | MEDIUM | Duplicated cumulative balance loops across 4 repositories/builders | Centralize cumulative verified balance calculation in `ledger_math.dart` | S |
| FIN-5 | MEDIUM | Audit entries use backdated `occurredAt` instead of real posting timestamp (`ledger_posting.dart:91`) | Record real wall-clock time (`now()`) in audit log entries | S |
| FIN-6 | MEDIUM | `dueDay` month-overflow risk if `dueDay > 28` | Clamp `dueDay` to month's last day when constructing `dueDate` in `mock_contributions_repository.dart:151` | S |
| FIN-7 | LOW | Missing ledger-readiness fields (`version`, `currency`, `sequenceNumber`) for Phase 5 backend | Add optional synchronization metadata to ledger domain models | M |
| FIN-8 | LOW | No timezone normalization (Nepal UTC+05:45) on date calculations | Normalize timestamps to UTC/NPT in period and date calculations | S |
