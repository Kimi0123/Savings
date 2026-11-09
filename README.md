# Broke Travelers

A group savings recordkeeping application for shared travel funds.

Broke Travelers is an immutable financial ledger and group transparency tool. It is NOT a bank, NOT a digital wallet, and NOT a payment processor. It does not hold funds, transmit money, or integrate with payment gateways. Real-world payments occur out-of-band; this app records and tracks verified balances.

## Status

Phase 2 Complete: Full offline mock-data client interface across all five primary tabs with verified accessibility, deterministic routing, and zero runtime backend dependencies. All data is local mock data and nothing is persisted or sent anywhere.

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
- Run application: `flutter run`
- Run test suite: `flutter test`
- Static analysis: `flutter analyze`
- Format check: `dart format --set-exit-if-changed .`

## Architecture

The codebase follows a strict feature-first architecture:

- `lib/app/`: Application shell, theme definitions, semantic color tokens, and GoRouter setup.
- `lib/core/`: Foundation constants, mock dataset (`lib/core/mock/`), and global providers. `core/` never imports from `features/`.
- `lib/features/`: Feature modules (`dashboard`, `group`, `members`, `notifications`, `profile`, `transactions`), each divided into:
  - `domain/`: Pure Dart entities and abstract repository interfaces.
  - `data/`: Mock and concrete repository implementations.
  - `presentation/`: Riverpod providers, screens, and reusable widgets.
- `lib/shared/`: Cross-feature primitives, UI widgets, enums, and the immutable `Money` model.

Repository interfaces decouple UI from data sources, allowing seamless substitution of mock implementations with future HTTP API clients. Every group-owned repository method requires a `groupId`, mirroring a future `/groups/:id` API boundary. Session providers derive that id from the authenticated session and refetch when the active group changes.

## Financial Rules

1. Integer Paisa: All monetary amounts are stored as 64-bit integer paisa (1 NPR = 100 paisa). Floating-point `double` is strictly prohibited for monetary values and domain arithmetic; doubles are restricted solely to display-level canvas chart plotting.
2. Verified Balance Separation: Pending transactions never affect verified balance figures. A pending payment remains unverified until explicitly confirmed.
3. Ledger Immutability: Posted ledger entries are never silently modified or deleted. Corrections are represented as compensating adjustment entries.
4. Server-Side Authority: All financial state transitions will be authoritatively validated and enforced server-side in subsequent phases.

## Member Roles

- Owner: Group creator with administrative and configuration authority.
- Treasurer: Manages fund collection, verifies incoming contributions, and records group expenses.
- Member: Standard participant with full visibility into ledger records, balances, and personal contributions.

## Theming and Accessibility

- Material 3 theme with fully paired light and dark palettes using centralized semantic tokens.
- Strict WCAG AA contrast compliance verified via automated contrast test suites (`contrast_test.dart`).
- Minimum tap targets enforce a 48x48 logical pixel minimum (`AppSpacing.minTapTarget`).
- Comprehensive screen matrix test (`screen_matrix_test.dart`) validates the primary screens across themes, compact surfaces (360x640, 320x568), and dynamic text scales (1.0x to 2.0x) without overflow.
- Built-in Flutter accessibility guidelines verified (`androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`).

## Project Phases

- Phase 1: Flutter foundation [DONE]
- Phase 2: Main interface (navigation shell, Home, Members, Activity, Updates, Profile, on mock data) [DONE]
- Phase 3: Functional mobile features (mock authentication, group management, invitations, roles and contributions periods done; payment submission, verification, approvals, notifications and reports in progress)
- Phase 4: Financial logic (monetary representation, contribution and balance calculations, transaction validation, ledger-ready domain, unit and integration tests) [PLANNED]
- Phase 5: Backend (Node.js, Express, TypeScript, PostgreSQL, Prisma, Firebase Authentication, API integration) [PLANNED]
- Phase 6: Web dashboard (React, Vite, TypeScript, Tailwind) [PLANNED]
- Phase 7: Production (security review, financial integrity testing, performance, deployment, documentation) [PLANNED]

## Authentication (Mock)

Authentication is currently implemented via an in-memory mock repository (`MockAuthRepository`) swappable via `authRepositoryProvider`.
- Demo credentials: `nirvan@example.com` / `Demo@1234` (quick-fill button available in debug mode).
- Security hygiene: Obscured password fields, zero credential logging/printing, and uniform password reset messaging preventing account enumeration.
- Firebase Authentication and backend authorization will be swapped in during Phase 7 without modifying presentation screen contracts.

## Groups (Mock)

`MockGroupStore` is a shared in-memory store for group records and user memberships. A signed-in user without a group can create one; the creator is inferred from the session, and the mock `/auth/me` equivalent refreshes the user group id afterward.

## Invitations (Mock)

Owners can create and revoke single-use invitation credentials. Invitations expire after seven days; invalid, expired, revoked, and used credentials share the same response. The mock enforces owner-only invitation management and lockout after repeated failed attempts; a future server must enforce these rules authoritatively. The seeded Himalayan Crew demo invitation is `HIMA2345`.

## Group settings (Mock)

Owners can rename a group and change its monthly due day. The mock store records each changed field as an audit entry. Monthly contribution is not editable until Phase 4 provides a versioned effective-from schedule, so historical ledger amounts are never silently rewritten.

## Roles and removal (Mock)

Owners alone can assign or remove the Treasurer role and remove active members. Removal is soft: the member receives a `leftAt` timestamp, their recorded payments remain in the ledger, and an audit entry is retained. Pending payments, the owner, and the last active Treasurer cannot be removed. Obligation views count active members, while ledger views include all recorded history. Ownership transfer and leaving a group are not implemented yet.
Removed members can be re-invited and receive a new roster entry; their old history keeps the original name.

## Contributions (Mock)

Monthly periods are derived from the ledger and roster. A member is obligated for a period when they joined before its end and have not left before its end; ledger totals retain former members' recorded payments while obligation totals include only members active for that period. The group's current monthly contribution applies to every period until Phase 4 adds a versioned effective-from schedule. Members can submit payments for open periods; Treasurers review them as described below.

## Payments (Mock)

Members record payments they made outside the app; the amount is server-set from the group's monthly contribution, with no partial or extra payments. Submissions remain pending until a treasurer reviews them, and a member can have one active submission per period. Duplicate references are normalized and checked per payment method. Overdue catch-up payments use `periodMonth`; receipts cannot be uploaded until backend support. This app never moves money.

## Payment verification (Mock)

Only Treasurers (not Owners alone) can verify or reject pending payments. Verification adds a payment to the verified balance; rejection requires a reason and allows resubmission. A treasurer cannot review their own payment while another treasurer exists; a sole treasurer may self-review. Reviewed entries are final in this version; reversals and adjustments come in Phase 4. Treasurers see the full reference while members see a masked reference. Reviews are recorded in the audit log.

## Transactions (Mock)

Treasurers record interest and expenses as verified entries; entries are never edited or deleted. Mistakes are corrected with linked reversal entries, and the verified balance can never go negative. Money text uses integer-only parsing.

## Approvals (Mock)

Requests snapshot eligible voters excluding the requester and use a strict-majority rule with early rejection. Votes are final; open requests expire after seven days and may be cancelled by their requester. Approval is not execution: only a Treasurer records the payment, using the request's fixed amount, payee and title after re-checking the balance. Each lifecycle action is audited; push notifications are not implemented.

## Known Limitations

- Authentication and all persistence are mock-only; all state resets on app restart.
- The default store is seeded with `g1` (Himalayan Crew); group creation and invitation joining remain local mock data only.
- Mock repositories are group-scoped and derive the viewer from the authenticated session user id; a backend will derive membership from authenticated server-side identity instead.
- Notification read state is held in memory via Riverpod and is not persisted across sessions.
- Activity screen and Home recent-activity models are separate mock data structures; they will be consolidated into a single source of truth in a future phase.
