# API Integration Guide

This document describes how to run Broke Travelers against the backend REST API, the Firebase Auth setup completed in Phase 5.8b, and the classification of API error codes.

---

## 1. Running Against Staging

By default, Broke Travelers runs completely offline with in-memory mock repositories (`lib/core/mock/`).

To connect to a deployed backend API instance (e.g. staging on Render):

```bash
flutter run \
  --dart-define=API_BASE_URL=https://<api-host>/v1 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<your-web-client-id>.apps.googleusercontent.com
```

### Configuration Resolution
- `ApiConfig.fromEnvironment()` inspects `--dart-define=API_BASE_URL`.
- If unset or empty: `apiEnabledProvider` is `false`, and the app defaults to `MockAuthRepository` and `MockProfileRepository`.
- If provided: `apiEnabledProvider` is `true`, stripping any trailing slashes and ensuring the `/v1` base path.

### Mock default guarantee
Without `--dart-define=API_BASE_URL`, the entire app and all tests run offline. Firebase is never imported or initialized. All 1,200+ tests pass without any native plugin or Firebase setup.

### Multi-Group Handling
- The backend orders groups by `joinedAt ASC`.
- Per contract section 1.2, the Flutter app uses `groups[0]` as the primary group until a full group switcher interface is introduced in Phase 6.

### Feature Status in API Mode
All features across the application (authentication, user profile, groups, members, invitations, contributions, payments, transactions, approvals, reconciliations, reports, dashboard, and notifications/updates) are fully connected to the backend REST API when `apiEnabledProvider` is true.

### Idempotency Keys
- Idempotent write endpoints (`POST /v1/groups`, `POST /v1/invitations/accept`, `POST /v1/groups/:id/invitations`, `POST /v1/groups/:id/payments`, `POST /v1/groups/:id/payments/:id/verify`, `POST /v1/groups/:id/payments/:id/reject`, `POST /v1/groups/:id/transactions`, `POST /v1/groups/:id/transactions/:id/reverse`, `POST /v1/groups/:id/approvals`, `POST /v1/groups/:id/approvals/:id/votes`, `POST /v1/groups/:id/approvals/:id/cancel`, `POST /v1/groups/:id/approvals/:id/execute`, `POST /v1/groups/:id/reconciliations`) require an `Idempotency-Key` header.
- The app generates UUIDv4 keys via `generateIdempotencyKey()` in `lib/core/api/idempotency_key.dart`.
- The same key must be retained across retries of the same user submission (reused on `network_error` retry, discarded on success or non-network error).

---

## 2. Firebase Setup (Phase 5.8b — Completed)

### Android Prerequisites

1. **Create a Firebase project** at https://console.firebase.google.com and add an Android app with package `com.example.broke_travelers`.
2. Download `google-services.json` and place it at `android/app/google-services.json`.
   - This file is listed in `.gitignore` and `android/.gitignore` — **never commit it**.
3. Enable **Email/Password** and **Google** sign-in providers in Firebase Console → Authentication → Sign-in method.
4. From the Google Cloud Console OAuth client associated with your Firebase project, copy the **Web application client ID** (not the Android client ID). Pass it as `--dart-define=GOOGLE_SERVER_CLIENT_ID=<client-id>`.

### What Was Done in 5.8b

| File | Purpose |
|---|---|
| `lib/features/authentication/data/firebase_auth_gateway.dart` | `FirebaseAuthGateway` — concrete `AuthGateway` + `IdTokenProvider` |
| `lib/app/bootstrap.dart` | Firebase init; `authGatewayProvider` override; fallback error screen |
| `lib/core/api/api_client.dart` | Added `close()` for resource cleanup |
| `lib/features/authentication/presentation/providers/auth_providers.dart` | `apiClientProvider` (shared, disposed); `signInWithGoogle()` on `AuthController` |
| `lib/features/profile/presentation/providers/profile_providers.dart` | `apiProfileRepositoryProvider` using shared `apiClientProvider` |
| `lib/features/authentication/presentation/screens/login_screen.dart` | "Continue with Google" button when `apiEnabledProvider` is true |
| `android/settings.gradle.kts`, `android/app/build.gradle.kts` | Google Services Gradle plugin v4.4.2 |
| `.gitignore`, `android/.gitignore` | `google-services.json` and `.kotlin/` ignored |

### Key Design Decisions

- **No `FirebaseOptions` / `firebase_options.dart`**: The gateway uses native JSON init (`google-services.json`) — no Dart-generated options file is needed.
- **`GOOGLE_SERVER_CLIENT_ID`** is required for the Google Sign-In ID token to be accepted by the backend. If missing, `signInWithGoogle()` throws `AuthException(AuthErrorCode.unknown)` immediately (no network call made).
- **User cancel** (`GoogleSignInExceptionCode.canceled`) maps to `AuthErrorCode.cancelled`. The login screen handles `cancelled` silently — no error banner is shown.
- **Shared `ApiClient`**: `apiClientProvider` creates one `http.Client` instance shared across auth and profile repositories. It is disposed when the provider scope is removed.
- **Error fallback screen**: If `Firebase.initializeApp()` throws (e.g. malformed `google-services.json`), `bootstrap()` renders a minimal `_FirebaseErrorApp` widget instead of crashing.

### Manual Test Checklist (Android only)

1. Build in mock mode (no `--dart-define`) — confirm all tests pass and app starts without Firebase errors.
2. Build with `--dart-define=API_BASE_URL=... --dart-define=GOOGLE_SERVER_CLIENT_ID=...`:
   - Launch on Android emulator/device with `google-services.json` present.
   - Confirm the "Continue with Google" button appears on the login screen.
   - Tap "Continue with Google" → Google account picker appears → sign in succeeds → user lands on home.
   - Tap "Sign in" with email/password credentials → sign in succeeds.
   - Pull-to-refresh profile screen → profile loads from API.
3. Remove `google-services.json` → confirm fallback error screen appears on API builds.
4. Dismiss Google sign-in picker (press back) → confirm no error banner appears (cancelled is silent).

---

## 3. Groups, Invitations and Members (Phase 5.8c — Completed)

In Phase 5.8c, the three core group/social repositories (`GroupsRepository`, `InvitationsRepository`, and `MembersRepository`) were connected to the backend REST API with strict DTO parsing and exact error mapping.

### Implemented Repositories & Providers

| Interface | API Implementation | Direct Provider | Switching Provider |
|---|---|---|---|
| `GroupsRepository` | `ApiGroupsRepository` | `apiGroupsRepositoryProvider` | `groupsRepositoryProvider` |
| `InvitationsRepository` | `ApiInvitationsRepository` | `apiInvitationsRepositoryProvider` | `invitationsRepositoryProvider` |
| `MembersRepository` | `ApiMembersRepository` | `apiMembersRepositoryProvider` | `membersRepositoryProvider` |

When `apiEnabledProvider` is false (default build), the switching providers return `MockGroupsRepository`, `MockInvitationsRepository`, and `MockMembersRepository`.

### Exact API Shapes vs Contract Documentation

During implementation, real API behavior from `broke_travelers_api` was audited and enforced strictly:

1. **Top-Level JSON Arrays**:
   - `GET /v1/groups/:groupId/invitations` returns a top-level array `[...]` (not `{ "invitations": [...] }`).
   - `GET /v1/groups/:groupId/members` returns a top-level array `[...]` (not `{ "members": [...] }`).
   - Handled via `ApiClient.getList()`, which strictly validates the response is a JSON list. `ApiClient.get()` strictly validates JSON objects and rejects lists.
2. **Invitation Creation & Deletion**:
   - `POST /v1/groups/:groupId/invitations` returns the invitation object directly at the root `{ id, code, status, expiresAt, createdAt }` (requires `Idempotency-Key`).
   - `DELETE /v1/groups/:groupId/invitations/:invitationId` returns `204 No Content` with an empty body.
   - `Invitation.groupId` is populated directly from the repository method argument, never parsed from server JSON.
3. **Invitation Acceptance**:
   - `POST /v1/invitations/accept` returns `{ "group": GroupResponse, "membershipId": string }` (requires `Idempotency-Key`). The client strictly extracts `group` and ignores `membershipId`.
4. **Member History & Nepal Standard Time (UTC+05:45)**:
   - In `GET /v1/groups/:groupId/members/:memberId`, each history item's `month` is a full UTC instant (e.g. `2026-10-31T18:15:00.000Z`).
   - Nepal Standard Time is fixed at UTC+05:45 with no Daylight Saving Time. The parser adds 5h45m to the parsed UTC instant, extracts the Nepal calendar year and month, and constructs `DateTime(year, month, 1)`.
   - This ensures timezone independence: `2026-10-31T18:15:00.000Z` resolves to November 2026 regardless of the device's local timezone.
5. **Member Not Found vs Group Not Found**:
   - `GET /v1/groups/:groupId/members/:memberId` returning `404` with code `member_not_found` returns `null` from `getMemberDetail()`.
   - `404` with code `group_not_found` throws `GroupAccessException`.
6. **Member Removal**:
   - `DELETE /v1/groups/:groupId/members/:memberId` returns `204 No Content` with an empty body.
   - Domain errors `cannot_remove_owner`, `member_has_pending_payments`, and `cannot_remove_last_treasurer` map to `MemberRemovalBlockedException` with corresponding `MemberRemovalBlockReason`.
7. **Idempotency Keys**:
   - `CreateGroupScreen`, `JoinGroupScreen`, and `InvitationsScreen` generate a UUIDv4 idempotency key per form attempt and reuse it upon retrying network errors.
8. **Session Refresh**:
   - Successful `createGroup` and `acceptInvitation` actions invoke `authControllerProvider.notifier.refreshUser()` to refresh `AuthUser.groupId` in session state.

---

## 4. Contributions, Payments and Transactions (Phase 5.8d — Completed)

In Phase 5.8d, the three financial and ledger repositories (`ContributionsRepository`, `PaymentsRepository`, and `TransactionsRepository`) were connected to the backend REST API with strict DTO parsing, exact error mapping, and NPT instant handling.

### Implemented Repositories & Providers

| Interface | API Implementation | Direct Provider | Switching Provider |
|---|---|---|---|
| `ContributionsRepository` | `ApiContributionsRepository` | `apiContributionsRepositoryProvider` | `contributionsRepositoryProvider` |
| `PaymentsRepository` | `ApiPaymentsRepository` | `apiPaymentsRepositoryProvider` | `paymentsRepositoryProvider` |
| `TransactionsRepository` | `ApiTransactionsRepository` | `apiTransactionsRepositoryProvider` | `transactionsRepositoryProvider` |

When `apiEnabledProvider` is false (default build), the switching providers return `MockContributionsRepository`, `MockPaymentsRepository`, and `MockTransactionsRepository`.

### Exact API Shapes vs Contract Documentation

During implementation, real API behavior from `broke_travelers_api` was audited and enforced strictly:

1. **Top-Level JSON Arrays**:
   - `GET /v1/groups/:groupId/contributions/periods` returns a top-level JSON array `ContributionPeriodSummaryDto[]` (not wrapped in an envelope).
   - `GET /v1/groups/:groupId/payments/my` returns a top-level JSON array `PaymentSubmissionDto[]` with masked reference numbers (e.g. `Ref ••••1234`).
   - `GET /v1/groups/:groupId/payments/pending` returns a top-level JSON array `PendingPaymentReviewDto[]` with raw reference numbers for Treasurer verification.
   - Handled via `ApiClient.getList()`, which strictly validates the response is a JSON list.
2. **Payment Period Date Parsing**:
   - `PaymentSubmission.periodMonth` and `PendingPaymentReview.periodMonth` from the API are `"YYYY-MM-01"` calendar date strings (e.g. `"2026-11-01"`), **not** NPT UTC instants.
   - Parsed with `DateTime.tryParse()` and normalized to `DateTime(parsed.year, parsed.month, 1)`.
3. **Contribution Periods & Nepal Standard Time (UTC+05:45)**:
   - In `ContributionPeriodSummaryDto`, `month` is a full UTC instant representing the start of the Nepal month (e.g. `2026-10-31T18:15:00.000Z` for November 2026 in NPT).
   - Nepal Standard Time helpers in `lib/core/api/npt_instant.dart`:
     - `parseNptMonthInstant(raw)`: adds 5h45m to the parsed UTC instant and returns `DateTime(npt.year, npt.month, 1)`.
     - `parseNptDateInstant(raw)`: adds 5h45m and returns `DateTime(npt.year, npt.month, npt.day)`.
     - `parseUtcInstant(raw)`: parses ISO-8601 UTC instant into a UTC `DateTime`.
     - `serializeOccurredAt(localDate)`: converts a calendar date chosen in the date picker to the **NPT start-of-day UTC instant** — `DateTime.utc(y, m, d).subtract(Duration(hours: 5, minutes: 45)).toIso8601String()` — independent of the device timezone. See **occurredAt decision** in section 4.1 below.
4. **Transactions Pagination & Hard Cap**:
   - `GET /v1/groups/:groupId/transactions` returns a paginated JSON object: `{ items: ActivityItemDto[], nextCursor: string | null, hasMore: bool }`.
   - Handled via `ApiClient.getPage()`, following cursors with a page size of 50 items up to a safety hard cap of 20 pages (1,000 items max).
5. **URL-Encoded Colon IDs**:
   - Transaction IDs have compound prefixes (e.g. `ledger:uuid` or `submission:uuid`).
   - All URL paths referencing transaction IDs (`/transactions/:tid` and `/transactions/:tid/reverse`) URL-encode the colons using `Uri.encodeComponent()` (e.g. `ledger%3A<uuid>`).
6. **Payment Reviews (Verify / Reject)**:
   - `POST /v1/groups/:groupId/payments/:submissionId/verify` returns `{ submission, ledgerEntry, ledgerEntryId }`. The Flutter client returns `void` and ignores the response body.
   - `POST /v1/groups/:groupId/payments/:submissionId/reject` returns `{ submission }`. The Flutter client returns `void`.
7. **Idempotency Keys**:
   - Idempotency keys (`UUIDv4`) are required and sent for:
     - `submitPayment` (`POST /groups/:groupId/payments`)
     - `verifyPayment` (`POST /groups/:groupId/payments/:submissionId/verify`)
     - `rejectPayment` (`POST /groups/:groupId/payments/:submissionId/reject`)
     - `recordTransaction` (`POST /groups/:groupId/transactions`)
     - `reverseTransaction` (`POST /groups/:groupId/transactions/:transactionId/reverse`)
   - Form controllers manage keys: generate fresh key per user submission, retain when the outcome is **unknown** (`network_error`, `invalid_response`, `unknown_error`, or HTTP status ≥ 500), and discard on success, definitive rejection (HTTP 4xx such as 400, 403, 404, 409, 422, 429), or `idempotency_conflict`. The `isUnknownOutcome()` helper in `lib/core/api/idempotency_tracker.dart` centralises this rule.
8. **Reference Privacy**:
   - Member payments list displays server-masked references.
   - Pending reviews for Treasurers include the raw reference for manual cross-verification with bank/e-wallet statements.
   - Raw references are never logged or included in error/exception objects.
9. **Error Code Mapping**:
   - `submitPayment`: `not_obligated`, `period_not_open`, `period_not_found`, `already_submitted`, `duplicate_reference`, `invalid_payment_input` -> `PaymentSubmissionException`.
   - `verifyPayment` / `rejectPayment`: `submission_not_found`, `already_reviewed`, `cannot_review_own_payment`, `invalid_review_input` -> `PaymentReviewException`.
   - `recordTransaction` / `reverseTransaction`: `invalid_transaction_input`, `transaction_not_found`, `transaction_not_reversible`, `transaction_already_reversed` -> `TransactionRecordingException`.
   - `getTransaction`: `transaction_not_found` (404) returns `null`.

---

## 5. Error Code Mapping & UNMAPPED Codes

API error envelopes adhere to `{ "error": { "code": string, "message": string, "requestId": string } }`.
Transport errors, timeouts, and parse failures are normalized into `ApiException`.

`ApiErrorMapper.map(ApiException e)` in `lib/core/api/api_error_mapper.dart` maps recognized domain codes to domain exceptions.

### Domain-Mapped Codes (Appendix 3)
| API Code | HTTP | Domain Exception | Target |
|---|---|---|---|
| `group_not_found` | 404 | `GroupAccessException` | `lib/core/error/group_access_exception.dart` |
| `forbidden` | 403 | `PermissionDeniedException` | `lib/core/error/permission_denied_exception.dart` |
| `invalid_group_settings` | 400 | `GroupValidationException` | `lib/core/error/group_validation_exception.dart` |
| `group_creation_failed` | 409 | `GroupCreationException` | `lib/core/error/group_creation_exception.dart` |
| `cannot_remove_owner` | 409 | `MemberRemovalBlockedException(isOwner)` | `lib/core/error/member_removal_blocked_exception.dart` |
| `member_has_pending_payments` | 409 | `MemberRemovalBlockedException(pendingPayments)` | `lib/core/error/member_removal_blocked_exception.dart` |
| `cannot_remove_last_treasurer` | 409 | `MemberRemovalBlockedException(lastTreasurer)` | `lib/core/error/member_removal_blocked_exception.dart` |
| `insufficient_balance` | 409 | `LedgerPostingException(insufficientBalance)` | `lib/core/error/ledger_posting_exception.dart` |
| `idempotency_conflict` | 409 | `ApiException` with fixed message (see Appendix 3) — surfaces via `e.message` in screens | `lib/core/api/api_client.dart` `_fixedMessageForCode` |
| `report_range_invalid` | 400 | `ReportRangeException` | `lib/core/error/report_range_exception.dart` |

### UNMAPPED Error Codes (Handled in UI Screens or Repositories)
The following codes from Appendix 3 do not map to domain exceptions; they are preserved as `ApiException` and handled directly in feature screens with fixed, non-leaking user-facing messages derived by `ApiClient`:

1. **Authentication & Session**:
   - `unauthenticated` (401) — handled by `ApiClient` 401 token refresh; surfaces as `invalidCredentials` on login.
   - `user_not_provisioned` (401) — handled by session endpoint.
   - `invalid_token_claims` (400) — token missing email; auth exception.
   - `email_not_verified` (403) — mapped to `AuthErrorCode.emailNotVerified`.
   - `invalid_credentials` (401) — mapped to `AuthErrorCode.invalidCredentials`.
   - `email_already_in_use` (409) — mapped to `AuthErrorCode.emailAlreadyInUse`.
   - `weak_password` (400) — mapped to `AuthErrorCode.weakPassword`.

2. **Middleware & Protocol**:
   - `idempotency_key_required` (400) — client developer error.
   - `invalid_idempotency_key` (400) — malformed key format.
   - `invalid_cursor` (400) — pagination cursor malformed.
   - `too_many_attempts` (429) — rate limiting; contains `retryAfterSeconds`.
   - `invalid_request` (400) — generic request validation error.

3. **Members & Invitations**:
   - `member_not_found` (404) — member profile / detail view.
   - `invitation_not_revocable` (409) — revoking already accepted/expired invite.
   - `invalid_invitation_code` (400) — uniform error for invalid/expired/revoked invite codes.
   - `already_in_group` (409) — user already active member.

4. **Payments & Submissions**:
   - `not_obligated` (400) — user not obligated for this period.
   - `period_not_open` (400) — submission before period opens.
   - `period_not_found` (404) — invalid period specified.
   - `already_submitted` (409) — payment already submitted for period.
   - `duplicate_reference` (409) — payment reference already recorded.
   - `invalid_payment_input` (400) — validation error on payment form.
   - `submission_not_found` (404) — treasurer reviewing missing submission.
   - `already_reviewed` (409) — payment review collision.
   - `cannot_review_own_payment` (403) — self-review check when other treasurer exists.
   - `invalid_review_input` (400) — invalid rejection reason or note.

5. **Transactions & Outflows**:
   - `invalid_transaction_input` (400) — invalid transaction parameters.
   - `transaction_not_found` (404) — transaction record not found.
   - `transaction_not_reversible` (400) — transaction kind cannot be reversed.
   - `transaction_already_reversed` (409) — reversal already posted.

6. **Approvals**:
   - `invalid_approval_input` (400) — approval form validation failure.
   - `not_enough_members` (400) — group size too small for approval.
   - `approval_not_found` (404) — approval request ID not found.
   - `approval_not_open` (409) — request closed or expired.
   - `approval_not_approved` (409) — execution before threshold reached.
   - `already_voted` (409) — duplicate vote attempt.
   - `not_eligible_to_vote` (403) — voting role check failure.
   - `cannot_vote_on_own_request` (403) — request creator vote restriction.
   - `approval_already_executed` (409) — duplicate execution attempt.
   - `cannot_execute_own_request` (403) — treasurer execution self-restriction.

7. **Reports & Reconciliations**:
   - `invalid_statement_date` (400) — future or invalid statement date.
   - `invalid_reconciliation_input` (400) — invalid balance or date format.
   - `reconciliation_already_recorded` (409) — reconciliation for date already exists.


---

## 6. Phase 5.8d Decisions, Known Limits and Intentional Differences

### 6.1 occurredAt Serialisation Decision

**Decision**: `serializeOccurredAt(DateTime localDate)` in `lib/core/api/npt_instant.dart` serialises a date-picker result as the **NPT 00:00 start-of-day UTC instant**:

```dart
DateTime.utc(y, m, d).subtract(const Duration(hours: 5, minutes: 45)).toIso8601String()
// e.g. 2026-11-15 → "2026-11-14T18:15:00.000Z"
```

**Rationale**: The server validates `occurredAt` in NPT wall-clock time (`src/domain/transaction-validators.ts`, function `assertValidRecordTransactionInput`):
- Must not be in the future (NPT now).
- Must not be more than 366 days before NPT now, **with time of day** — meaning the 366th calendar day is below the cutoff after 00:00 NPT.

Sending UTC 00:00 (the device-local midnight) would be device-timezone-dependent and could land at the wrong calendar day in Nepal. Sending the NPT start of day is timezone-independent and always unambiguously within the allowed window for the picked date.

**Date picker window** (`record_transaction_screen.dart`):
- In API mode (`apiEnabledProvider` true): `firstDate = today - 365 days`. The 366th NPT day can be rejected with time-of-day precision; using 365 days gives a safe margin.
- In mock mode: `firstDate = today - 366 days` (no server-side window; keep existing behaviour).

### 6.2 Known Limits

| Limit | Description |
|---|---|
| Transaction list hard cap | `GET /v1/groups/:groupId/transactions` is paged (50 items/page, max 20 pages = **1,000 items**). The Flutter client does not load beyond 1,000 items. If the group has more entries, only the latest 1,000 are shown. |

### 6.3 Contract-vs-Code Mismatches Found in 5.8d

The following mismatches were found during 5.8d between `docs/api-contract.md` and the actual API source code and integration tests. The Flutter client follows the **code**, not the contract document.

| Endpoint | Contract says | Code/tests show | Flutter behaviour |
|---|---|---|---|
| `GET /v1/groups/:groupId/contributions/periods` | Wrapped envelope | Bare JSON array | Uses `getList()` |
| `GET /v1/groups/:groupId/payments/my` | Wrapped envelope | Bare JSON array | Uses `getList()` |
| `GET /v1/groups/:groupId/payments/pending` | Wrapped envelope | Bare JSON array | Uses `getList()` |
| `PaymentSubmission.periodMonth` | NPT UTC instant | `"YYYY-MM-01"` calendar date string | Parsed with `DateTime.tryParse()` |
| `PendingPaymentReview.periodMonth` | NPT UTC instant | `"YYYY-MM-01"` calendar date string | Parsed with `DateTime.tryParse()` |
| `referenceMasked` format in contract | `ESW-***-12345` | `Ref ••••<last4>` or `Ref ••••` (see `src/domain/reference-masking.ts`) | Passes through as-is; never parsed |

### 6.4 Intentional Differences Between Server and Flutter Mock

| Behaviour | Server | Flutter Mock |
|---|---|---|
| Short reference masking | Always `Ref ••••` (never reveals ≤4 chars) | `my_payments_screen.dart` renders short references in full for the authenticated owner |

This is a deliberate product decision noted in `src/domain/reference-masking.ts`: *"This intentionally differs from the Flutter client UI expression"*. The server hides short references from the API; the Flutter mock shows them to the owner for usability.

---

## 7. Approvals (Phase 5.8e — Completed)

In Phase 5.8e, `ApprovalsRepository` was connected to the backend REST API. All six approval operations (`getApprovals`, `getApproval`, `createApproval`, `vote`, `cancelApproval`, `executeApproval`) are API-backed when `apiEnabledProvider` is true.

### Implemented Repository & Provider

| Interface | API Implementation | Direct Provider | Switching Provider |
|---|---|---|---|
| `ApprovalsRepository` | `ApiApprovalsRepository` | `apiApprovalsRepositoryProvider` | `approvalsRepositoryProvider` |

When `apiEnabledProvider` is false (default build), the switching provider returns `MockApprovalsRepository`.

### Still Mock in API Mode

Reports, reconciliations, dashboard, and updates still use mock repositories in API mode (Phase 6).

### Endpoint Mapping

| Flutter method | Endpoint | Idempotency-Key required | Request body fields | Response shape |
|---|---|---|---|---|
| `getApprovals` | `GET /v1/groups/:groupId/approvals` | No | — | `{ items, nextCursor, hasMore }` paginated |
| `getApproval` | `GET /v1/groups/:groupId/approvals/:approvalId` | No | — | `ApprovalRequestDto` |
| `createApproval` | `POST /v1/groups/:groupId/approvals` | **Yes** | `kind, amountPaisa, title, payee, description?` | `201 ApprovalRequestDto` |
| `vote` | `POST /v1/groups/:groupId/approvals/:approvalId/votes` | **Yes** | `vote: 'approve'|'reject'` | `ApprovalRequestDto` |
| `cancelApproval` | `POST /v1/groups/:groupId/approvals/:approvalId/cancel` | **Yes** | `{}` (empty object) | `ApprovalRequestDto` |
| `executeApproval` | `POST /v1/groups/:groupId/approvals/:approvalId/execute` | **Yes** | `method?: 'cash'|'bankTransfer'|'esewa'|'khalti'` | `ApprovalRequestDto` |

> **Vote route note**: The API has two aliases (`/votes` and `/vote`). The integration tests canonically use `/votes`. Flutter always sends to `/votes`.

### Entity Mapping

- `kind`: `'withdrawal'` → `ActivityKind.withdrawal`, `'expense'` → `ActivityKind.expense`. Unknown kind → `invalid_response`.
- `status`: `open/approved/rejected/cancelled/expired/executed` → `ApprovalStatus.*`. Unknown status → `invalid_response`.
- `amountPaisa`: must be `int`; `double` or `String` → `invalid_response`.
- `createdAt`, `expiresAt`, `closedAt`: parsed as UTC instants via `parseUtcInstant()`.
- `executedTransactionId`: opaque `String?`; passed through untouched.
- `myVote`: `'approve'` → `ApprovalVoteChoice.approve`, `'reject'` → `ApprovalVoteChoice.reject`, `null` → `null`. Unknown string → `invalid_response`.
- `votes[].vote` (vote records in `_mapVoteRecord`): uses field `'choice'` (not `'vote'`). Unknown choice → `invalid_response`.

### Pagination

`getApprovals` follows cursor pagination identical to `getTransactions`:
- Page size: 50 items per request.
- Hard cap: 20 pages (1,000 items max).

### Idempotency Keys

The 4 write operations (`createApproval`, `vote`, `cancelApproval`, `executeApproval`) accept an optional `String? idempotencyKey` parameter.  
Screens use `IdempotencySlot` (single key) or `IdempotencySlotMap` (key per approval × action) to generate, retain, or clear keys:
- Retained on unknown outcome: `network_error`, `invalid_response`, `unknown_error`, or HTTP status ≥ 500.
- Cleared on success, any definitive 4xx, or `idempotency_conflict`.

Invitation creation (`InvitationsScreen`) also uses this pattern (fix landed in Step 1 of 5.8e).

### Error Code Mapping (Approvals-specific)

These codes are mapped **inside `ApiApprovalsRepository._mapException()`**, not by `ApiErrorMapper`:

| API Code | HTTP | Mapped to |
|---|---|---|
| `invalid_approval_input` | 400 | `ApprovalException(invalidInput)` |
| `insufficient_balance` | 400/409 | `ApprovalException(insufficientBalance)` |
| `not_enough_members` | 400 | `ApprovalException(notEnoughMembers)` |
| `approval_not_found` | 404 | `ApprovalException(notFound)` |
| `approval_not_open` | 409 | `ApprovalException(notOpen)` |
| `approval_not_approved` | 409 | `ApprovalException(notApproved)` |
| `already_voted` | 409 | `ApprovalException(alreadyVoted)` |
| `not_eligible_to_vote` | 403 | `ApprovalException(notEligible)` |
| `cannot_vote_on_own_request` | 403 | `ApprovalException(ownRequest)` |
| `cannot_execute_own_request` | 403 | `ApprovalException(ownRequest)` |
| `approval_already_executed` | 409 | `ApprovalException(alreadyExecuted)` |
| `forbidden` | 403 | `PermissionDeniedException()` |
| `group_not_found` | 404 | `GroupAccessException()` |
| _(any other)_ | any | Falls through to `ApiErrorMapper.map(e)` → `ApiException` |

> **`getApproval` special case**: HTTP 404 with code `approval_not_found` returns `null` (not an exception). HTTP 404 with code `group_not_found` throws `GroupAccessException`.

### UNMAPPED List (per repository, 5.8e additions)

**Local codes** (generated by Flutter client, never sent by server):

| Code | Source | Description |
|---|---|---|
| `network_error` | `ApiClient` | No connection / timeout |
| `invalid_response` | `ApiClient` / repository DTOs | Non-JSON body, type mismatch, unknown enum |
| `unknown_error` | `ApiClient` | Unexpected exception during request |

**Server codes — mapped in `ApiApprovalsRepository`** (listed above).

**Server codes — not yet produced by approvals endpoints but covered by `ApiErrorMapper`**:
- `idempotency_conflict` → `ApiException` with fixed text (from `ApiErrorMapper`).
- `idempotency_key_required`, `invalid_idempotency_key`, `too_many_attempts`, `invalid_cursor`, `invalid_request` → `ApiException` with fixed messages.

### Known Limits

| Limit | Description |
|---|---|
| Approvals list hard cap | `GET /v1/groups/:groupId/approvals` is paged (50 items/page, max 20 pages = **1,000 items**). Only the latest 1,000 open/closed approvals are shown. |

### Contract-vs-Code Mismatches Found in 5.8e

| Item | Contract says | Code/tests show | Flutter behaviour |
|---|---|---|---|
| Vote body field | Docs unclear | Schema `approvals.ts` accepts `{ vote: 'approve'|'reject' }` | Sends `{ "vote": "approve"|"reject" }` |
| Vote route alias | Contract mentions `/vote` | Integration tests use `/votes` | Flutter uses `/votes` |
| `createApproval` response code | 200 in some contract tables | Integration tests assert 201 | Flutter accepts both 2xx (via `ApiClient.post`) |

---

## 6. Reconciliation, Reports, Dashboard, and Updates (Phase 5.8f — Completed)

Phase 5.8f implemented API-backed repositories for the final four data features: Bank Reconciliation, Financial Reports, Group Dashboard, and Member Updates / Notifications.

### Implemented Repositories & Providers

| Interface | API Implementation | Direct Provider | Switching Provider |
|---|---|---|---|
| `ReconciliationRepository` | `ApiReconciliationRepository` | `apiReconciliationRepositoryProvider` | `reconciliationRepositoryProvider` |
| `ReportsRepository` | `ApiReportsRepository` | `apiReportsRepositoryProvider` | `reportsRepositoryProvider` |
| `DashboardRepository` | `ApiDashboardRepository` | `apiDashboardRepositoryProvider` | `dashboardRepositoryProvider` |
| `UpdatesRepository` | `ApiUpdatesRepository` | `apiUpdatesRepositoryProvider` | `updatesRepositoryProvider` |

### Endpoint and Parameter Mapping

| Method | Endpoint | Idempotency Key | Body / Query Params | Response Shape |
|---|---|---|---|---|
| `getReconciliations` | `GET /v1/groups/:groupId/reconciliations` | No | None | Bare JSON array `ReconciliationDto[]` |
| `getRecordedBalance` | `GET /v1/groups/:groupId/reconciliations/recorded-balance` | No | `?date=YYYY-MM-DD` | `{ "date": string, "recordedBalancePaisa": int }` |
| `recordReconciliation` | `POST /v1/groups/:groupId/reconciliations` | **Yes** | `{ "statementDate": "YYYY-MM-DD", "bankBalancePaisa": int, "note"?: string }` | `ReconciliationDto` (201 Created) |
| `getMonthlyReport` | `GET /v1/groups/:groupId/reports/monthly` | No | `?month=YYYY-MM` | `MonthlyReportDto` |
| `getMemberReport` | `GET /v1/groups/:groupId/reports/members` | No | `?month=YYYY-MM` | `MemberReportDto` |
| `getAnnualReport` | `GET /v1/groups/:groupId/reports/annual` | No | `?year=YYYY` | `AnnualReportDto` |
| `getOutflowReport` | `GET /v1/groups/:groupId/reports/expenses` or `/withdrawals` | No | `?year=YYYY` | `OutflowReportDto` |
| `getDashboardSummary` | `GET /v1/groups/:groupId/dashboard` | No | None | `DashboardSummaryDto` |
| `getUpdates` | `GET /v1/groups/:groupId/updates` | No | None | `{ "updates": UpdateItemDto[] }` envelope |
| `markRead` | `POST /v1/groups/:groupId/updates/read` | No | `{ "ids": string[] }` (max 50 per chunk) | `{ "markedCount": int }` |
| `markAllRead` | `POST /v1/groups/:groupId/updates/read-all` | No | `{}` | `{}` |

### Date & Financial Serialization Rules

1. **`statementDate` serialization**: Formatted via `serializeStatementDate(date)` as `YYYY-MM-DD` from date calendar components directly, independent of local host timezone. Server validates against Nepal wall-clock midnight.
2. **`month` query parameter**: Formatted via `serializeMonth(month)` as `YYYY-MM`.
3. **Instants**: Timestamps (`recordedAt`, `occurredAt`, `createdAt`) are parsed as UTC instants via `parseUtcInstant()`.
4. **Money**: All amounts are strictly integer paisa (`Money.paisa()`). Any `double` or `string` in monetary fields triggers `invalid_response`.

### Updates Target Mapping

The API uses a discriminated union on `target.type`:
- `payments` → `UpdateTarget.payments()`
- `verifyPayments` → `UpdateTarget.verifyPayments()`
- `approvalDetail` → `UpdateTarget.approvalDetail(approvalId)`
- `reconciliation` → `UpdateTarget.reconciliation()`
- `contributions` → `UpdateTarget.contributions()`
- `none` or unknown → `UpdateTarget.none()`

### Error Code Mapping

#### Reconciliation
- `invalid_statement_date` / `invalid_reconciliation_input` → `ReconciliationException(invalidInput)`
- `reconciliation_already_recorded` → `ReconciliationException(alreadyRecorded)`
- `forbidden` → `PermissionDeniedException()`
- `group_not_found` → `GroupAccessException()`

#### Reports
- `report_range_invalid` → `ReportRangeException()`
- `forbidden` → `PermissionDeniedException()`
- `group_not_found` → `GroupAccessException()`

#### Dashboard & Updates
- `forbidden` → `PermissionDeniedException()`
- `group_not_found` → `GroupAccessException()`
- All others fall through to `ApiErrorMapper.map(e)`

### Known Limits

| Limit | Description |
|---|---|
| Member report | Read-only per-month snapshot. |
| Updates batching | `POST /updates/read` allows at most 50 IDs per call. Flutter splits larger lists into 50-item batches automatically. |
| Nepal wall clock | Statement dates and occurredAt instants align with Nepal Standard Time (UTC+05:45). |
| Reports history window | Reports cannot query periods before the group's `createdAt` date. |

### Contract-vs-Code Mismatches Found in 5.8f

| Item | Contract says | Code/tests show | Flutter behaviour |
|---|---|---|---|
| Reconciliation list | Wrapped or bare | Bare array `ReconciliationDto[]` | Parsed via `_client.getList` |
| Updates response | Bare array in some tables | Wrapped `{ "updates": [...] }` envelope | Parsed from `json['updates']` |
| Outflow report routes | `/reports/outflows` in old docs | Split into `/reports/expenses` and `/reports/withdrawals` | Routed based on `kind.isOutflow` |

---

## 7. Comprehensive Manual Device Test Checklist

Use this checklist when validating an end-to-end build on a physical Android device or emulator with `--dart-define=API_BASE_URL=https://<api-host>/v1`.

### Pre-requisites
- [ ] `android/app/google-services.json` present.
- [ ] Backend API running and reachable from device network.
- [ ] Run command:
  ```bash
  flutter run \
    --dart-define=API_BASE_URL=https://<api-host>/v1 \
    --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
  ```

### Authentication & Session
- [ ] App launches into Login Screen without Firebase initialization error.
- [ ] Email/password login with valid credentials navigates to Home Screen.
- [ ] "Continue with Google" opens Google Sign-In sheet; completing sign-in navigates to Home.
- [ ] Dismissing Google Sign-In sheet returns silently without error toasts or banners.

### Dashboard & Navigation
- [ ] Dashboard displays live group verified balance, monthly target, and period status.
- [ ] Recent activity lists recent verified transactions and pending submissions.
- [ ] Upcoming deadlines show current and next period contribution deadlines.
- [ ] Bottom navigation badge reflects unread update count.

### Contributions & Payments
- [ ] Navigate to Contributions screen; current period shows status (due date, expected amount).
- [ ] Submit payment with method and reference; record appears in pending status.
- [ ] Double-tap submit; verify only one payment request is sent (idempotency key protection).

### Verification & Reconciliation (Treasurer / Owner)
- [ ] Log in as Treasurer; pending payment appears in review list.
- [ ] Verify payment; verified balance increases on Dashboard and ledger.
- [ ] Navigate to Reconciliation screen; enter bank balance and date.
- [ ] Submit reconciliation; difference matches expected calculation and appears in history.

### Reports
- [ ] Open Reports screen; monthly report displays breakdown (contributions, expenses, net).
- [ ] Toggle to Member report; verify per-member contribution statuses.
- [ ] Switch to Annual report; view month-by-month and year-to-date totals.
- [ ] Inspect Expense and Withdrawal outflow reports.

### Notifications / Updates
- [ ] Tap bell / Updates tab; verify updates list loads.
- [ ] Tap an update item; badge count decrements and item marks as read.
- [ ] Tap "Mark all as read"; all items mark as read and badge disappears.

---

## 8. Email Verification Flow & Rollout (Phase 6.0 — Completed)

When `REQUIRE_VERIFIED_EMAIL=true` is set on the server, `POST /v1/session` returns `403 email_not_verified` if the Firebase ID token claim `email_verified` is `false`.

### Client Flow

1. User registers or signs in via email/password or Google Sign-In.
2. Firebase returns an ID token with claim `email_verified: false`.
3. Flutter calls `POST /v1/session`; server rejects with `403 email_not_verified`.
4. Flutter maps the 403 to `AuthException(AuthErrorCode.emailNotVerified)`.
5. Login and Register screens catch `emailNotVerified` and navigate to `/verify-email` (`VerifyEmailScreen`) instead of displaying an error banner.
6. The user receives Firebase's verification email and opens the link in their email client.
7. The user returns to the app and taps **"I've verified my email"**.
8. App invokes `AuthGateway.reloadAndRefreshVerification()`:
   - `user.reload()` — reloads the user's account data from Firebase.
   - `user.getIdToken(true)` — force-refreshes the ID token so the new `email_verified: true` claim is embedded in the token.
9. If `emailVerified` is `true`, the app calls `POST /v1/session` with the refreshed token, successfully establishing a server session.
10. `AuthController` transitions state to `Authenticated`, and the router guard navigates to `/home` (or `/group-setup` if no group).

> **Why the ID token must be force-refreshed:**
> The `email_verified` claim is embedded inside the cryptographically signed Firebase ID token. Firebase clients cache ID tokens for up to one hour. Without `forceRefresh: true` (`getIdToken(true)`), the cached token containing `email_verified: false` would continue to be transmitted to the server, and `POST /v1/session` would repeatedly fail with 403.

### Resend Cooldown

The UI enforces a 60-second cooldown timer between resend verification requests to prevent email spam and rate limiting. The timer runs via `Timer.periodic`, is cleanly canceled on screen disposal, and disables the "Resend email" button while active.

### Rollout Order

> [!IMPORTANT]
> **Ship the new APK first!** Old application builds lack the `/verify-email` route and do not force-refresh the ID token upon verification. If `REQUIRE_VERIFIED_EMAIL=true` is enabled before users have the new APK, users whose emails are unverified will be trapped on the login screen.

1. Build and distribute the release APK containing the Phase 6.0 email verification screen.
2. Set `REQUIRE_VERIFIED_EMAIL=true` in `render.yaml` (or Render environment settings).
3. Commit, push server configuration, and trigger a Manual Deploy on Render.

### Users Registered Before the Flag Was Enabled

Users who registered before `REQUIRE_VERIFIED_EMAIL=true` was activated and already hold a valid session cookie will continue to access the app uninterrupted. When their session cookie expires and they next attempt to sign in:
- `POST /v1/session` will return `403 email_not_verified`.
- The app will seamlessly redirect them to `/verify-email`.
- They can tap **"Resend email"**, click the link in their inbox, and tap **"I've verified my email"** to pass through.

### Email Verification Manual Device Checklist

- [ ] **1. Unverified attempt error:** Register a new account; receive verification email in inbox; tap **"I've verified my email"** *before* clicking the verification link; verify error banner displays: *"Please verify your email address before joining or creating a group."*
- [ ] **2. Successful verification:** Click the verification link in the email client; return to the app; tap **"I've verified my email"**; verify app force-refreshes token, establishes session, and transitions to Home or Group Setup.
- [ ] **3. Resend cooldown:** Tap **"Resend email"**; verify info banner appears (*"Verification email sent. Please check your inbox."*); verify button label changes to *"Resend email in 60s"* counting down, and button is disabled during countdown.
- [ ] **4. Switch account:** On verify email screen, tap **"Use a different account"**; verify user is signed out of Firebase and navigated back to the Login screen.
- [ ] **5. App restart retention:** While on the verify email screen, kill the app process; re-open app and sign in with the unverified account; verify app immediately routes back to `/verify-email`.
