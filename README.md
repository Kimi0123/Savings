# Broke Travelers

A group savings recordkeeping application for shared travel funds.

Broke Travelers is an immutable financial ledger and group transparency tool. It is NOT a bank, NOT a digital wallet, and NOT a payment processor. It does not hold funds, transmit money, or integrate with payment gateways. Real-world payments occur out-of-band; this app records and tracks verified balances.

## Status
Phase 5 Complete: All features (authentication, profile, groups, members, invitations, contributions, payments, transactions, approvals, reconciliations, reports, dashboard, and updates) are fully API-backed when `apiEnabledProvider` is true (`--dart-define=API_BASE_URL=...`). Default build remains 100% intact with in-memory mock repositories; all test suites pass without network or Firebase setup. See `docs/api-integration.md` for setup and run commands.

## Tech Stack
- Flutter 3.44.0 / Dart 3.12.0
- State Management: Flutter Riverpod 3.4.3 (NotifierProvider, FutureProvider, ProviderScope)
- Navigation: GoRouter 17.5.0 with StatefulShellRoute.indexedStack
- Icons: Lucide Icons Flutter 4.0.2
- Typography: Google Fonts 8.2.1 (Inter) with offline fallbacks for automated testing
- Formatting: Intl 0.20.2 (DateFormat, NumberFormat)
- Charts: fl_chart 1.3.0

## How to Run
- Install dependencies: `flutter pub get`
- Run application (default offline mock mode): `flutter run`
- Run application against API backend (Android only):
  ```bash
  flutter run \
    --dart-define=API_BASE_URL=https://<api-host>/v1 \
    --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
  ```
  > Requires `android/app/google-services.json` (never committed — see `docs/api-integration.md`).
- Run test suite: `flutter test`
- Static analysis: `flutter analyze`
- Format check: `dart format --set-exit-if-changed lib test`

## Architecture
The codebase follows a strict feature-first architecture:
- `lib/app/`: Application shell, theme definitions, semantic color tokens, and GoRouter setup.
- `lib/core/`: Foundation constants, mock dataset (`lib/core/mock/`), and global providers. `core/` never imports from `features/`.
- `lib/features/`: Feature modules (`dashboard`, `group`, `members`, `notifications`, `profile`, `transactions`), each divided into `domain/` entities/interfaces, `data/` repositories, and `presentation/` providers/screens/widgets.
- `lib/shared/`: Cross-feature primitives, UI widgets, enums, and the immutable `Money` model.

Repository interfaces decouple UI from data sources, allowing substitution of mock implementations with future HTTP API clients. Every group-owned repository method requires a `groupId`, mirroring a future `/groups/:id` API boundary. Session providers derive it from the authenticated session and refetch when the active group changes.

## Financial Rules
1. Integer Paisa: All monetary amounts use integer paisa (1 NPR = 100 paisa). `double` is prohibited for monetary values and domain arithmetic; it is restricted to display-level chart plotting.
2. Verified Balance Separation: Pending transactions never affect verified balance figures.
3. Ledger Immutability: Posted ledger entries are never silently modified or deleted. Corrections are compensating adjustment entries.
4. Server-Side Authority: Financial transitions will be validated and enforced server-side in subsequent phases.

## Member Roles
- Owner: Group creator with administrative and configuration authority.
- Treasurer: Manages fund collection, verifies incoming contributions, and records group expenses.
- Member: Standard participant with visibility into ledger records, balances, and personal contributions.

## Theming and Accessibility
- Material 3 theme with paired light and dark palettes using centralized semantic tokens.
- WCAG AA contrast is verified via automated contrast tests.
- Minimum tap targets enforce 48x48 logical pixels (`AppSpacing.minTapTarget`).
- The screen matrix validates themes, compact surfaces (360x640, 320x568), and text scales (1.0x to 2.0x).
- Flutter tap-target, labeled-tap-target and text-contrast guidelines are tested.

## Project Phases
- Phase 1: Flutter foundation [DONE]
- Phase 2: Main interface [DONE]
- Phase 3: Functional mobile features (mock authentication, group management, invitations, roles, contributions, payments, verification, approvals, reports, reconciliation, notifications and updates) [DONE]
- Phase 4: Financial logic [DONE]
- Phase 5: Backend (Node.js, Express, TypeScript, PostgreSQL, Prisma, Firebase Authentication, API integration) [IN PROGRESS — 5.8b Firebase auth wiring complete]
- Phase 6: Web dashboard (React, Vite, TypeScript, Tailwind) [PLANNED]
- Phase 7: Production (security review, financial integrity testing, performance, deployment) [PLANNED]

## Authentication
In **mock mode** (default): uses `MockAuthRepository` — no network, no Firebase, fully offline.
- Demo credentials: `nirvan@example.com` / `Demo@1234`.
- Password fields are obscured; credentials are never logged; password reset messaging prevents account enumeration.

In **API mode** (`--dart-define=API_BASE_URL=...`):
- `FirebaseAuthGateway` wraps Firebase Auth and Google Sign-In.
- Email/password sign-in is backed by Firebase and POST /v1/session.
- "Continue with Google" button appears on the login screen (requires `GOOGLE_SERVER_CLIENT_ID`).
- User cancel from Google sign-in is silently ignored — no error banner shown.
- See `docs/api-integration.md` for full setup including `google-services.json` placement and OAuth client configuration.

## Groups (Mock)
`MockGroupStore` is a shared in-memory store for group records and user memberships. A signed-in user without a group can create one; the creator is inferred from the session.

## Invitations (Mock)
Owners can create and revoke single-use invitation credentials. Invitations expire after seven days; invalid, expired, revoked and used credentials share one response. The seeded Himalayan Crew demo invitation is `HIMA2345`.

## Group settings (Mock)
Owners can rename a group and change its monthly due day; changes are audited. Monthly contribution is not editable until a versioned effective-from schedule prevents rewriting historical amounts.

## Roles and removal (Mock)
Owners assign or remove Treasurer roles and remove active members. Removal is soft (`leftAt`); recorded payments and audit history remain. Pending payments, the owner and the last active Treasurer cannot be removed. Obligation views count active members; ledger views retain all history. Ownership transfer and leaving are not implemented. Re-invited members get a new roster entry; old history retains the original name.

## Contributions (Mock)
Monthly periods derive from ledger and roster. Obligation counts use membership active for the period; ledger totals retain former members' payments. The current monthly contribution applies to every period until a versioned schedule exists. Members can submit payments for open periods; Treasurers review them below.

## Payments (Mock)
Members record out-of-app payments; the amount is set from the group's monthly contribution. Submissions stay pending until a Treasurer reviews them; one active submission per period is allowed. References are checked per payment method. Catch-up payments use `periodMonth`; receipts await backend support. This app never moves money.

## Payment verification (Mock)
Only Treasurers (not Owners alone) can verify or reject pending payments. Verification changes the verified balance; rejection requires a reason and allows resubmission. A Treasurer cannot review their own payment while another Treasurer exists; a sole Treasurer may self-review. Reviews are final here; reversals and adjustments come later. Reviews are audited.

## Transactions (Mock)
Treasurers record interest and expenses as verified entries. Entries are never edited or deleted; mistakes use linked reversals, and verified balance cannot go negative. Money text uses integer-only parsing.

## Approvals (Mock)
Requests snapshot eligible voters excluding the requester and use a strict-majority rule with early rejection. Votes are final; open requests expire after seven days and may be cancelled by their requester. Approval is not execution: only a Treasurer records the payment, using the request's fixed amount, payee and title after re-checking the balance. Each lifecycle action is audited; push notifications are not implemented.

## Reports (mock)
Active members can view monthly balance and contribution reports, member-wise contribution progress, annual savings summaries with monthly breakdown and closing-balance charts, and outflow reports for expenses and withdrawals grouped by month. All report metrics derive from verified ledger entries and active obligations; pending payments are excluded from verified balances.

## Bank reconciliation (mock)
Compares statement balances from external bank or wallet accounts against the app's verified recorded balance on a selected date. The app never alters financial records due to a mismatch. Treasurers can record new reconciliations with statement dates, balances, and optional notes; duplicate dates are rejected. The latest reconciliation status and difference appear on the Home balance card.

## Updates (mock)
The updates feed is derived dynamically per viewer from store state rather than stored statically. Events include member payment verification, rejection (with reason) and pending status, open-period contribution due reminders for unpaid/pending members, approval requests needing the member's vote, requester lifecycle updates (approved, rejected, executed, expired), bank reconciliations (matched and mismatch), and treasurer-specific queues (awaiting verification with separation-of-duties rules, approved requests awaiting execution). Read state is tracked in-memory, persists across refreshes, and feeds the bottom navigation unread badge. Push notifications are not implemented (Phase 5).

## Known Limitations
- Authentication and persistence are mock-only; state resets on app restart.
- The default store seeds `g1` (Himalayan Crew); group creation and invitation joining are local mock data.
- Repositories derive the viewer from the session; a backend will derive membership from authenticated server identity.
- Notification read state is in-memory only.
- Activity screen and Home recent-activity models are separate mock structures to be consolidated later.
