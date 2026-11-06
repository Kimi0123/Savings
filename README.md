# Broke Travelers

A group savings recordkeeping application for shared travel funds.

Broke Travelers is an immutable financial ledger and group transparency tool. It is NOT a bank, NOT a digital wallet, and NOT a payment processor. It does not hold funds, transmit money, or integrate with payment gateways. Real-world payments occur out-of-band; this app records and tracks verified balances.

## Status

Phase 2 Complete: Full offline mock-data client interface across all five primary tabs with verified accessibility, deterministic routing, and zero runtime backend dependencies.

## Tech Stack

- Flutter 3.29.0 / Dart 3.7.0
- State Management: Flutter Riverpod 3 (NotifierProvider, FutureProvider, ProviderScope)
- Navigation: GoRouter with StatefulShellRoute.indexedStack
- Icons: Lucide Icons Flutter
- Typography: Google Fonts (Inter) with offline fallbacks for automated testing
- Formatting: Intl (DateFormat, NumberFormat)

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
- `lib/features/`: Feature modules (`dashboard`, `members`, `notifications`, `profile`, `transactions`), each divided into:
  - `domain/`: Pure Dart entities and abstract repository interfaces.
  - `data/`: Mock and concrete repository implementations.
  - `presentation/`: Riverpod providers, screens, and reusable widgets.
- `lib/shared/`: Cross-feature primitives, UI widgets, enums, and the immutable `Money` model.

Repository interfaces decouple UI from data sources, allowing seamless substitution of mock implementations with future HTTP API clients.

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
- Comprehensive screen matrix test (`screen_matrix_test.dart`) validates all 7 screens across themes, compact surfaces (360x640, 320x568), and dynamic text scales (1.0x to 2.0x) without overflow.
- Built-in Flutter accessibility guidelines verified (`androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`).

## Project Phases

- Phase 1: Core domain models, Money value object, mock data, and baseline architecture [DONE]
- Phase 2: Full interactive UI, 5 primary tabs, navigation shell, and accessibility hardening [DONE]
- Phase 3: Backend service integration, authentication, and live synchronization [PLANNED]
- Phase 4: Production hardening, offline persistence, and deployment [PLANNED]
