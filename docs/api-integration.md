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

### Known limitations
groups, members, invitations, contributions, payments, approvals, reports and updates still use mock repositories in API mode, so creating a group in API mode does not reach the server until 5.8c.

### Idempotency Keys
- Idempotent write endpoints (`POST /v1/groups`, `POST /v1/invitations/accept`, financial posts) require an `Idempotency-Key` header.
- The app generates UUIDv4 keys via `generateIdempotencyKey()` in `lib/core/api/idempotency_key.dart`.
- The same key must be retained across retries of the same user submission.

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

## 3. Error Code Mapping & UNMAPPED Codes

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
| `idempotency_conflict` | 409 | `LedgerPostingException(insufficientBalance)` | `lib/core/error/ledger_posting_exception.dart` |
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
