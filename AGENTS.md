# Broke Travelers - agent instructions

Flutter app (Dart, Material 3, Riverpod 3 without codegen, GoRouter, fl_chart, intl, lucide_icons_flutter). Group savings RECORDKEEPING app. It is NOT a bank, wallet or payment processor. Backend API exists (Phase 5); mock data remains the default. The API is enabled via `--dart-define=API_BASE_URL=https://<api-host>/v1`.

## Workflow rules
- Work on the branch you are told to use. Never use git stash, git reset --hard, git checkout . or force pushes. Never push.
- Inspect files before editing. One task at a time. No unrelated refactoring. No new dependencies unless the task says so.
- Do not touch android/, ios/, macos/, windows/, linux/, web/. Verify with: git diff --stat -- android ios macos windows linux web (must be empty).
- If the Flutter SDK is not available in your environment (flutter --version fails), STOP and say so. Never claim analyze/test/run results you did not actually obtain.
- After changes always run: dart format --set-exit-if-changed . ; flutter analyze (must be zero issues) ; flutter test (all pass).
- Repositories that read or write group data must use the SAME MockGroupStore instance (pass `store:`). Never pass a groups map to a constructor that would create its own store: stores deep-copy. A task is not done until the FULL `flutter test` suite has run green; targeted runs are not enough.
- Commit messages must match their content: production code changes belong in fix/feat/refactor commits, never in commits labelled test:. Audit entries are append-only: never overwrite an existing audit entry; use builders so the final text is known when the entry is written.
- Reports must match the code exactly: use real identifiers (e.g. PaymentStatus.pendingVerification, AppStatusChip). Do not invent values, counts or hex colors.
- Never change production behavior just to satisfy a test assertion. If a test fixture collides with legitimate production data, change the fixture, or ask. Explain any production change made in response to a test failure.
- Long commands: run tests per file/directory; run the screen matrix in the background and poll its log.

## Architecture
- Feature-first: lib/features/<name>/{domain,data,presentation}; lib/app (router, shell, theme); lib/core (providers, error, mock data); lib/shared (models, enums, widgets, utils).
- core/ must NOT import from features/. AuthController must not import other features' providers.
- Repositories are abstract interfaces with mock implementations ("Mock data; replaced by an API-backed repository later."). Presentation reads only through providers.
- Mock data lives in lib/core/mock (per-group MockGroupData keyed by group id; seeded group 'g1').
- Group-owned repository calls take a required groupId (mirrors /groups/:id). Unknown/inaccessible group -> GroupAccessException (no ids or messages in it). A known group with no data is a valid empty state. Never pass a viewer/user id from the client.
- Providers for failing reads use retry: noAutoRetry (manual retry only).
- Contribution periods and obligations derive from roster and ledger through deriveObligationStatus; do not duplicate status rules.

## Financial rules (critical)
- Money is integer paisa (Money in lib/shared/models/money.dart). NEVER use double for money. The only allowed money-derived double is display-only chart plotting in savings_growth_chart.dart.
- Pending/unverified payments NEVER count toward the verified balance. Posted ledger entries are never silently edited; corrections are reversals/adjustments.
- All signed ledger math goes through `signedPaisa`; reversals are linked entries (`reversesEntryId`) and the original is never modified; parse money text with integer-only code.
- Approval is not execution: only a Treasurer records the payment; the amount, payee and title come from the request. Ledger postings go through `postVerifiedEntry`.
- Audit: grep -rn "double" lib/shared/models/money.dart lib/features/*/domain lib/features/*/data lib/core/mock lib/core/error  -> must be empty.

## UI rules
- Colors only from Theme/ColorScheme/AppSemanticColors/AppColors; no hex literals in widgets. Spacing/sizes from AppSpacing named constants; no magic numbers in widgets.
- Brand-green TEXT/icons on surfaces use AppSemanticColors brandText (light #177D52), never colorScheme.primary (2.4:1 on white). Primary is for fills.
- Status is never color-only (icon + label). Tap targets >= 48dp. Visible labels on form fields. Never show raw exception text; use fixed friendly messages.
- Every screen must have loading, error (with retry) and empty states where relevant, and must not overflow at 320x568 with text scale 2.0 in light and dark. test/app/screen_matrix_test.dart enforces this plus Flutter's accessibility guidelines.
- Security: never print/log credentials or ids; password fields obscured, autocorrect/enableSuggestions off; no account enumeration on password reset.
- No print() in lib/.
- Invitation codes are credentials: never log them or put them in exceptions, and keep invalid/expired/revoked/used responses indistinguishable.
- Owner-only operations throw PermissionDeniedException in mocks; unknown/foreign groups throw GroupAccessException.
- Mock stores deep-copy seed data; seed lists are unmodifiable. Never mutate global kMock* data.
- Never silently rewrite financial history: configuration changes that affect money need an effective-from schedule.
- Membership changes never alter recorded payments; removal is soft (`leftAt`). Obligation views use active members; ledger views include all entries.
- Only the Treasurer role verifies payments (Owner alone is not enough); a treasurer cannot review their own payment while another treasurer exists; reviewed entries are final; store references as entered and normalize only for comparison.
- Payment submissions never accept a client amount; the server derives it. Contribution periods use `MockLedgerEntry.effectivePeriodMonth`; balance history uses `occurredAt`.
- Updates are derived from store events per viewer; never show references, ids or other members' pending amounts in Updates.

## API rules (Phase 5)
- Mock data remains the default build behavior. The REST API is enabled only via `--dart-define=API_BASE_URL=https://<api-host>/v1`.
- Multi-group rule: `groups[0]` is used until a group switcher UI is added in Phase 6 (API orders groups by `joinedAt ASC`).
- Idempotency key rules: UUIDv4 generated per form submission instance via `generateIdempotencyKey()`; reused on retry of the same operation, never across different operations.
- Error-mapping source of truth: `lib/core/api/api_error_mapper.dart` and `docs/api-contract.md` appendix 3. Domain repositories map recognized codes to domain exceptions; unmapped codes surface as `ApiException` with non-leaking fixed messages.

