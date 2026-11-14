/// Maps [ApiException] codes to domain exceptions.
library;

import '../../core/error/group_access_exception.dart';
import '../../core/error/group_creation_exception.dart';
import '../../core/error/group_validation_exception.dart';
import '../../core/error/ledger_posting_exception.dart';
import '../../core/error/member_removal_blocked_exception.dart';
import '../../core/error/permission_denied_exception.dart';
import '../../core/error/report_range_exception.dart';
import 'api_exception.dart';

/// Maps an [ApiException] to the appropriate domain exception, or rethrows
/// the [ApiException] unchanged if no domain mapping exists.
///
/// Codes that map to domain exceptions (from Appendix 3 of api-contract.md):
/// - `group_not_found`               → [GroupAccessException]
/// - `forbidden`                     → [PermissionDeniedException]
/// - `invalid_group_settings`        → [GroupValidationException]
/// - `group_creation_failed`         → [GroupCreationException]
/// - `cannot_remove_owner`           → [MemberRemovalBlockedException(isOwner)]
/// - `member_has_pending_payments`   → [MemberRemovalBlockedException(pendingPayments)]
/// - `cannot_remove_last_treasurer`  → [MemberRemovalBlockedException(lastTreasurer)]
/// - `insufficient_balance`          → [LedgerPostingException(insufficientBalance)]
/// - `idempotency_conflict`          → [LedgerPostingException(insufficientBalance)]
///   (closest existing code; conflict is surfaced as a posting failure)
/// - `report_range_invalid`          → [ReportRangeException]
///
/// UNMAPPED codes (handled as [ApiException] by the UI layer):
/// - `member_not_found`              — handled per screen
/// - `unauthenticated`               — handled by [ApiAuthRepository]
/// - `user_not_provisioned`          — handled by [ApiAuthRepository]
/// - `invalid_token_claims`          — handled by [ApiAuthRepository]
/// - `email_not_verified`            — handled by [ApiAuthRepository]
/// - `invalid_credentials`           — handled by [ApiAuthRepository]
/// - `email_already_in_use`          — handled by [ApiAuthRepository]
/// - `weak_password`                 — handled by [ApiAuthRepository]
/// - `idempotency_key_required`      — middleware / developer error
/// - `invalid_idempotency_key`       — middleware / developer error
/// - `invalid_cursor`                — middleware / pagination
/// - `invitation_not_revocable`      — handled per screen
/// - `invalid_invitation_code`       — handled per screen
/// - `already_in_group`              — handled per screen
/// - `too_many_attempts`             — handled per screen (uses retryAfterSeconds)
/// - `not_obligated`                 — handled per screen
/// - `period_not_open`               — handled per screen
/// - `period_not_found`              — handled per screen
/// - `already_submitted`             — handled per screen
/// - `duplicate_reference`           — handled per screen
/// - `invalid_payment_input`         — handled per screen
/// - `submission_not_found`          — handled per screen
/// - `already_reviewed`              — handled per screen
/// - `cannot_review_own_payment`     — handled per screen
/// - `invalid_review_input`          — handled per screen
/// - `invalid_transaction_input`     — handled per screen
/// - `transaction_not_found`         — handled per screen
/// - `transaction_not_reversible`    — handled per screen
/// - `transaction_already_reversed`  — handled per screen
/// - `invalid_approval_input`        — handled per screen
/// - `not_enough_members`            — handled per screen
/// - `approval_not_found`            — handled per screen
/// - `approval_not_open`             — handled per screen
/// - `approval_not_approved`         — handled per screen
/// - `already_voted`                 — handled per screen
/// - `not_eligible_to_vote`          — handled per screen
/// - `cannot_vote_on_own_request`    — handled per screen
/// - `approval_already_executed`     — handled per screen
/// - `cannot_execute_own_request`    — handled per screen
/// - `invalid_statement_date`        — handled per screen
/// - `invalid_reconciliation_input`  — handled per screen
/// - `reconciliation_already_recorded` — handled per screen
/// - `invalid_request`               — generic; handled per screen
/// - `network_error`                 — transport-level; handled per screen
/// - `invalid_response`              — parse failure; handled per screen
/// - `unknown_error`                 — fallback; handled per screen
class ApiErrorMapper {
  const ApiErrorMapper._();

  /// Maps [e] to a domain exception, or returns [e] unchanged.
  ///
  /// Call this in repositories to surface familiar domain types to callers
  /// that already handle them.
  static Exception map(ApiException e) {
    return switch (e.code) {
      'group_not_found' => const GroupAccessException(),
      'forbidden' => const PermissionDeniedException(),
      'invalid_group_settings' => const GroupValidationException(),
      'group_creation_failed' => const GroupCreationException(),
      'cannot_remove_owner' => const MemberRemovalBlockedException(
        MemberRemovalBlockReason.isOwner,
      ),
      'member_has_pending_payments' => const MemberRemovalBlockedException(
        MemberRemovalBlockReason.pendingPayments,
      ),
      'cannot_remove_last_treasurer' => const MemberRemovalBlockedException(
        MemberRemovalBlockReason.lastTreasurer,
      ),
      'insufficient_balance' => const LedgerPostingException(
        LedgerPostingErrorCode.insufficientBalance,
      ),
      'idempotency_conflict' => const LedgerPostingException(
        LedgerPostingErrorCode.insufficientBalance,
      ),
      'report_range_invalid' => const ReportRangeException(),
      _ => e,
    };
  }
}
