# Financial Design: Payment Submission Ledger Separation (FIN-1) & Idempotency (FIN-3)

## 1. FIN-1: Separating Payment Submissions from the Immutable Ledger

### Current Architecture & Defects
Currently, `submitPayment` appends a `MockLedgerEntry` with `status: PaymentStatus.pendingVerification` directly to `group.entries`. During treasurer review, `MockPaymentsRepository._applyReview` modifies the entry in-place (`group.entries[index] = entry.copyWith(status: status)`), violating append-only ledger immutability. Rejected entries remain permanently in `group.entries`.

### Proposed Architecture
1. **Dedicated Submissions Store**: Maintain `MockPaymentSubmission` in `store.submissions` as the state machine for member payments (`pendingVerification`, `verified`, `rejected`).
2. **Immutable Ledger Postings**: `group.entries` becomes strictly append-only. Only verified transactions enter the ledger, posted exclusively via `postVerifiedEntry`. Unverified and rejected submissions never exist in `group.entries`.
3. **Linkage**: When a treasurer verifies a submission, `postVerifiedEntry` generates an immutable `MockLedgerEntry` (`kind: ActivityKind.contribution`), and the submission records `postedLedgerEntryId = entry.id`.

### Affected Readers of `group.entries`
- **Dashboard (`MockDashboardRepository`)**:
  - `verifiedBalance`: Reads `verifiedBalancePaisa(group.entries)` (unchanged).
  - `pendingAmount`: Sums `store.submissions` where `status == pendingVerification` instead of inspecting `ledger`.
  - `recentActivity`: Queries union of `group.entries` (posted items) and pending `store.submissions`.
- **Payments (`MockPaymentsRepository`)**:
  - `getMyPayments` and `getPendingVerifications`: Query `store.submissions` directly.
- **Contributions (`MockContributionsRepository`)**:
  - Derives period totals and member obligations by joining roster against `store.submissions` (for pending/rejected) and `group.entries` (for verified).
- **Reports (`report_builders.dart`)**:
  - `MonthlyReport.pending`: Sourced from period submissions rather than unverified ledger lines.
- **Updates (`MockUpdatesRepository`)**:
  - Reminders and verification notices generated directly from `store.submissions`.

### Affected Existing Test Files
- `test/features/payments/mock_payments_repository_test.dart`
- `test/features/payments/payment_review_test.dart`
- `test/app/payment_submission_e2e_test.dart`
- `test/app/payment_verification_e2e_test.dart`
- `test/features/transactions/activity_queries_test.dart`
- `test/core/obligation_status_test.dart`

### Incremental Migration Plan
1. **Phase A (Dual Write)**: Ensure every `submitPayment` writes a complete `MockPaymentSubmission` to `store.submissions`.
2. **Phase B (Reader Migration)**: Migrate readers (`Dashboard`, `Payments`, `Contributions`, `Reports`) to read pending state from `store.submissions`.
3. **Phase C (Ledger Hardening)**: Update `_applyReview` to call `postVerifiedEntry` on verification and stop writing pending/rejected entries to `group.entries`.

### Key Risks
- **Feed Ordering**: Activity feeds must merge two streams (pending submissions and posted ledger entries) deterministically by timestamp and ID.
- **Reference Collision**: Reference uniqueness checks must validate across both active submissions and posted entries.

---

## 2. FIN-3: Idempotency Keys for Financial Write Operations

### Proposed Architecture
To guarantee at-most-once execution across network retries, app restarts, and concurrent requests:
1. **Client Token Generation**: Forms generate a client-side UUID v4 token upon initialization (scoped to the lifetime of the form session).
2. **Repository API Signature**: Add optional `String? idempotencyKey` to:
   - `MockPaymentsRepository.submitPayment`
   - `MockTransactionsRepository.recordTransaction`
   - `MockApprovalsRepository.executeApproval`
   - `MockReconciliationRepository.recordReconciliation`
3. **Idempotency Cache**: `MockGroupStore` stores `Map<String, IdempotencyRecord>` keyed by `"$groupId:$operation:$idempotencyKey"`:
   - **Replay (Same Payload)**: Returns the cached result without re-executing ledger posting or audit logs.
   - **Conflict (Mismatched Payload)**: Throws `IdempotencyConflictException` if the same key is reused with different arguments.
4. **Relationship to UI `inFlight` Guards**:
   - The UI's `if (_inFlight) return;` prevents local double-tap race conditions while a button is active.
   - Idempotency keys protect against asynchronous network failures, retry timeouts, and process terminations where the client cannot determine if the operation succeeded.

---

## 3. Open Design Questions
1. **Activity Feed Layering**: Should pending submissions be unified with ledger entries inside the repository layer (e.g. `ActivityRepository`), or should domain/presentation compose two separate repository streams?
2. **Reversals vs Submissions**: If a verified contribution is reversed in the future, should the associated submission remain `verified` with a linked reversal ledger entry, or transition to a distinct `reversed` submission state?
3. **Reference Uniqueness Scope**: Should duplicate reference checks reject references previously used in *rejected* submissions, or allow reuse once rejected?
4. **Idempotency Retention**: For the Phase 5 backend, what retention window (e.g., 24 or 48 hours) should be enforced before idempotency keys expire?
