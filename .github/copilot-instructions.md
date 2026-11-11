# Broke Travelers - Copilot instructions

Flutter app (Dart, Material 3, Riverpod 3 without codegen, GoRouter, fl_chart, intl, lucide_icons_flutter). A group savings RECORDKEEPING app. It is NOT a bank, wallet or payment processor. All data is local mock data; the backend comes in Phase 5. Read AGENTS.md in the repo root for the full rules.

## Workflow
- Branch: the one you are told to use. Never use git stash, git reset --hard, git checkout . or force push. Never push.
- One task at a time; inspect files before editing; no unrelated refactoring; no new dependencies.
- Do not touch android/, ios/, macos/, windows/, linux/, web/.
- After changes run: dart format --set-exit-if-changed . ; flutter analyze (zero issues) ; flutter test (all pass). Long tests: run per file/directory; run test/app/screen_matrix_test.dart alone.
- Repositories that read or write group data must use the SAME MockGroupStore instance (pass `store:`). Never pass a groups map to a constructor that would create its own store: stores deep-copy. A task is not done until the FULL `flutter test` suite has run green; targeted runs are not enough.
- Commit messages must match their content: production code changes belong in fix/feat/refactor commits, never in commits labelled test:. Audit entries are append-only: never overwrite an existing audit entry; use builders so the final text is known when the entry is written.
- Never claim you ran something you did not. If a command could not run, say so.
- Never change production behavior only to satisfy a test. If a fixture collides with real data, change the fixture. Explain any production change made after a test failure.
- Reports must match the code exactly (real identifiers such as PaymentStatus.pendingVerification, AppStatusChip).

## Architecture
- Feature-first: lib/features/<name>/{domain,data,presentation}; lib/app; lib/core (providers, error, mock); lib/shared.
- core/ must not import features/. Repositories are interfaces with mock implementations. Presentation reads only through providers.
- Group-owned repository calls take a required groupId. Unknown/foreign group -> GroupAccessException; missing role -> PermissionDeniedException; no details in either. Failing reads use retry: noAutoRetry.
- Mock stores deep-copy seed data; never mutate global kMock* lists. Roster entries are never deleted: removed members get leftAt. ACTIVE roster (leftAt == null) for obligation views; FULL roster only for historical names. Authorize against the active roster and never call .single on a roster filter.

## Financial rules
- Money is integer paisa (Money). NEVER double for money (only display-only chart plotting). Pending payments never count as verified. Membership changes never alter recorded payments. Posted ledger entries are never edited silently.

## UI rules
- Colors from Theme/ColorScheme/AppSemanticColors only; brand-green text uses AppSemanticColors.brandText. No hex or magic numbers in widgets (AppSpacing constants).
- Status is never color-only; tap targets >= 48dp; visible form labels; fixed friendly error text, never raw exceptions.
- Every screen: loading, error+retry, empty states; no overflow at 320x568 with text scale 2.0 in light and dark.
- Never log credentials, invitation codes or ids; no print() in lib/.