import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_error_mapper.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/group_creation_exception.dart';
import 'package:broke_travelers/core/error/group_validation_exception.dart';
import 'package:broke_travelers/core/error/ledger_posting_exception.dart';
import 'package:broke_travelers/core/error/member_removal_blocked_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/error/report_range_exception.dart';

ApiException _apiEx(String code, {int? httpStatus}) =>
    ApiException(code: code, message: 'fixed message', httpStatus: httpStatus);

void main() {
  group('ApiErrorMapper.map', () {
    // ── Domain-mapped codes ──────────────────────────────────────────────────

    test('group_not_found → GroupAccessException', () {
      expect(
        ApiErrorMapper.map(_apiEx('group_not_found', httpStatus: 404)),
        isA<GroupAccessException>(),
      );
    });

    test('forbidden → PermissionDeniedException', () {
      expect(
        ApiErrorMapper.map(_apiEx('forbidden', httpStatus: 403)),
        isA<PermissionDeniedException>(),
      );
    });

    test('invalid_group_settings → GroupValidationException', () {
      expect(
        ApiErrorMapper.map(_apiEx('invalid_group_settings', httpStatus: 400)),
        isA<GroupValidationException>(),
      );
    });

    test('group_creation_failed → GroupCreationException', () {
      expect(
        ApiErrorMapper.map(_apiEx('group_creation_failed', httpStatus: 409)),
        isA<GroupCreationException>(),
      );
    });

    test('cannot_remove_owner → MemberRemovalBlockedException(isOwner)', () {
      final ex = ApiErrorMapper.map(
        _apiEx('cannot_remove_owner', httpStatus: 409),
      );
      expect(ex, isA<MemberRemovalBlockedException>());
      expect(
        (ex as MemberRemovalBlockedException).reason,
        equals(MemberRemovalBlockReason.isOwner),
      );
    });

    test(
      'member_has_pending_payments → MemberRemovalBlockedException(pendingPayments)',
      () {
        final ex = ApiErrorMapper.map(
          _apiEx('member_has_pending_payments', httpStatus: 409),
        );
        expect(ex, isA<MemberRemovalBlockedException>());
        expect(
          (ex as MemberRemovalBlockedException).reason,
          equals(MemberRemovalBlockReason.pendingPayments),
        );
      },
    );

    test(
      'cannot_remove_last_treasurer → MemberRemovalBlockedException(lastTreasurer)',
      () {
        final ex = ApiErrorMapper.map(
          _apiEx('cannot_remove_last_treasurer', httpStatus: 409),
        );
        expect(ex, isA<MemberRemovalBlockedException>());
        expect(
          (ex as MemberRemovalBlockedException).reason,
          equals(MemberRemovalBlockReason.lastTreasurer),
        );
      },
    );

    test(
      'insufficient_balance → LedgerPostingException(insufficientBalance)',
      () {
        final ex = ApiErrorMapper.map(
          _apiEx('insufficient_balance', httpStatus: 409),
        );
        expect(ex, isA<LedgerPostingException>());
        expect(
          (ex as LedgerPostingException).code,
          equals(LedgerPostingErrorCode.insufficientBalance),
        );
      },
    );

    test(
      'idempotency_conflict → LedgerPostingException(insufficientBalance)',
      () {
        final ex = ApiErrorMapper.map(
          _apiEx('idempotency_conflict', httpStatus: 409),
        );
        expect(ex, isA<LedgerPostingException>());
      },
    );

    test('report_range_invalid → ReportRangeException', () {
      expect(
        ApiErrorMapper.map(_apiEx('report_range_invalid', httpStatus: 400)),
        isA<ReportRangeException>(),
      );
    });

    // ── Unmapped codes — returned as ApiException unchanged ──────────────────

    final unmappedCodes = [
      'member_not_found',
      'unauthenticated',
      'user_not_provisioned',
      'invalid_token_claims',
      'email_not_verified',
      'invalid_credentials',
      'email_already_in_use',
      'weak_password',
      'idempotency_key_required',
      'invalid_idempotency_key',
      'invalid_cursor',
      'invitation_not_revocable',
      'invalid_invitation_code',
      'already_in_group',
      'too_many_attempts',
      'not_obligated',
      'period_not_open',
      'period_not_found',
      'already_submitted',
      'duplicate_reference',
      'invalid_payment_input',
      'submission_not_found',
      'already_reviewed',
      'cannot_review_own_payment',
      'invalid_review_input',
      'invalid_transaction_input',
      'transaction_not_found',
      'transaction_not_reversible',
      'transaction_already_reversed',
      'invalid_approval_input',
      'not_enough_members',
      'approval_not_found',
      'approval_not_open',
      'approval_not_approved',
      'already_voted',
      'not_eligible_to_vote',
      'cannot_vote_on_own_request',
      'approval_already_executed',
      'cannot_execute_own_request',
      'invalid_statement_date',
      'invalid_reconciliation_input',
      'reconciliation_already_recorded',
      'invalid_request',
      'network_error',
      'invalid_response',
      'unknown_error',
      'some_future_unknown_code',
    ];

    for (final code in unmappedCodes) {
      test('unmapped code "$code" is returned as ApiException', () {
        final input = _apiEx(code, httpStatus: 400);
        final result = ApiErrorMapper.map(input);
        expect(
          result,
          isA<ApiException>(),
          reason: '"$code" should remain an ApiException (unmapped)',
        );
        expect((result as ApiException).code, equals(code));
      });
    }
  });
}
