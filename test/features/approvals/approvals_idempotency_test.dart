import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/approvals/domain/repositories/approvals_repository.dart';
import 'package:broke_travelers/features/approvals/presentation/providers/approvals_providers.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/models/money.dart';

import '../../helpers/test_app.dart';

class _RecordingApprovalsRepo implements ApprovalsRepository {
  final List<String?> createKeys = [];
  final List<String?> voteKeys = [];
  final List<String?> cancelKeys = [];
  final List<String?> executeKeys = [];

  Object? failWith;

  ApprovalRequest _sampleRequest({
    String id = 'req-1',
    ApprovalStatus status = ApprovalStatus.open,
    String? executedTransactionId,
  }) {
    return ApprovalRequest(
      id: id,
      kind: ActivityKind.withdrawal,
      title: 'Camping Gear',
      payee: 'Store',
      description: 'Tent',
      amount: const Money.paisa(200000),
      requesterMemberId: 'm-1',
      requesterName: 'Aashish',
      createdAt: DateTime(2026, 11, 1),
      expiresAt: DateTime(2026, 11, 8),
      status: status,
      eligibleCount: 3,
      approveCount: 0,
      rejectCount: 0,
      votesNeeded: 2,
      votes: const [],
      myVote: null,
      isMine: true,
      canVote: false,
      closedAt: null,
      executedTransactionId: executedTransactionId,
    );
  }

  @override
  Future<ApprovalRequest> createApproval({
    required String groupId,
    required ActivityKind kind,
    required Money amount,
    required String title,
    required String payee,
    String? description,
    String? idempotencyKey,
  }) async {
    createKeys.add(idempotencyKey);
    if (failWith != null) {
      final err = failWith!;
      failWith = null;
      throw err;
    }
    return _sampleRequest();
  }

  @override
  Future<ApprovalRequest> vote({
    required String groupId,
    required String requestId,
    required ApprovalVoteChoice choice,
    String? idempotencyKey,
  }) async {
    voteKeys.add(idempotencyKey);
    if (failWith != null) {
      final err = failWith!;
      failWith = null;
      throw err;
    }
    return _sampleRequest(id: requestId);
  }

  @override
  Future<ApprovalRequest> cancelApproval({
    required String groupId,
    required String requestId,
    String? idempotencyKey,
  }) async {
    cancelKeys.add(idempotencyKey);
    if (failWith != null) {
      final err = failWith!;
      failWith = null;
      throw err;
    }
    return _sampleRequest(id: requestId, status: ApprovalStatus.cancelled);
  }

  @override
  Future<ApprovalRequest> executeApproval({
    required String groupId,
    required String requestId,
    PaymentMethod? method,
    String? idempotencyKey,
  }) async {
    executeKeys.add(idempotencyKey);
    if (failWith != null) {
      final err = failWith!;
      failWith = null;
      throw err;
    }
    return _sampleRequest(
      id: requestId,
      status: ApprovalStatus.executed,
      executedTransactionId: 'ledger:entry-1',
    );
  }

  @override
  Future<List<ApprovalRequest>> getApprovals({required String groupId}) async =>
      [];

  @override
  Future<ApprovalRequest?> getApproval({
    required String groupId,
    required String requestId,
  }) async => _sampleRequest(id: requestId);
}

void main() {
  group('Approvals Idempotency Keys Matrix', () {
    late _RecordingApprovalsRepo repo;
    late ProviderContainer container;

    setUp(() {
      repo = _RecordingApprovalsRepo();
      container = ProviderContainer(
        overrides: [
          ...testAuthOverrides(
            fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
          ),
          approvalsRepositoryProvider.overrideWithValue(repo),
        ],
      );
    });

    tearDown(() => container.dispose());

    // ── Write 1: createApproval ──────────────────────────────────────────────
    group('createApproval', () {
      Future<void> doCreate({
        Money amount = const Money.paisa(200000),
        String title = 'Camping Gear',
      }) async {
        await container
            .read(createApprovalControllerProvider.notifier)
            .create(
              kind: ActivityKind.withdrawal,
              amount: amount,
              title: title,
              payee: 'Store',
              description: 'Tent',
            );
      }

      test('network_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], equals(key1));
      });

      test('502 keeps', () async {
        repo.failWith = const ApiException(
          code: 'bad_gateway',
          message: 'Bad gateway',
          httpStatus: 502,
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], equals(key1));
      });

      test('504 keeps', () async {
        repo.failWith = const ApiException(
          code: 'gateway_timeout',
          message: 'Gateway timeout',
          httpStatus: 504,
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], equals(key1));
      });

      test('invalid_response keeps', () async {
        repo.failWith = const ApiException(
          code: 'invalid_response',
          message: 'Malformed JSON',
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], equals(key1));
      });

      test('unknown_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'unknown_error',
          message: 'Unknown client error',
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], equals(key1));
      });

      test('400 clears', () async {
        repo.failWith = const ApiException(
          code: 'invalid_approval_input',
          message: 'Invalid input',
          httpStatus: 400,
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], isNot(equals(key1)));
      });

      test('409 clears', () async {
        repo.failWith = const ApiException(
          code: 'insufficient_balance',
          message: 'Insufficient balance',
          httpStatus: 409,
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], isNot(equals(key1)));
      });

      test('idempotency_conflict clears', () async {
        repo.failWith = const ApiException(
          code: 'idempotency_conflict',
          message: 'Conflicting payload',
          httpStatus: 409,
        );
        await expectLater(doCreate(), throwsA(isA<ApiException>()));
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], isNot(equals(key1)));
      });

      test('success clears', () async {
        await doCreate();
        final key1 = repo.createKeys.single!;

        await doCreate();
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], isNot(equals(key1)));
      });

      test('input change clears', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(
          doCreate(title: 'Gear 1'),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.createKeys.single!;

        await doCreate(title: 'Gear 2');
        expect(repo.createKeys.length, 2);
        expect(repo.createKeys[1], isNot(equals(key1)));
      });
    });

    // ── Write 2: vote ────────────────────────────────────────────────────────
    group('vote', () {
      Future<void> doVote({
        String requestId = 'req-1',
        ApprovalVoteChoice choice = ApprovalVoteChoice.approve,
      }) async {
        await container
            .read(voteApprovalControllerProvider.notifier)
            .vote(requestId: requestId, choice: choice);
      }

      test('network_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], equals(key1));
      });

      test('502 keeps', () async {
        repo.failWith = const ApiException(
          code: 'bad_gateway',
          message: 'Bad gateway',
          httpStatus: 502,
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], equals(key1));
      });

      test('504 keeps', () async {
        repo.failWith = const ApiException(
          code: 'gateway_timeout',
          message: 'Gateway timeout',
          httpStatus: 504,
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], equals(key1));
      });

      test('invalid_response keeps', () async {
        repo.failWith = const ApiException(
          code: 'invalid_response',
          message: 'Malformed response',
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], equals(key1));
      });

      test('unknown_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'unknown_error',
          message: 'Unknown client error',
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], equals(key1));
      });

      test('400 clears', () async {
        repo.failWith = const ApiException(
          code: 'invalid_approval_input',
          message: 'Invalid input',
          httpStatus: 400,
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], isNot(equals(key1)));
      });

      test('403/409 clears', () async {
        repo.failWith = const ApiException(
          code: 'already_voted',
          message: 'Already voted',
          httpStatus: 409,
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], isNot(equals(key1)));
      });

      test('idempotency_conflict clears', () async {
        repo.failWith = const ApiException(
          code: 'idempotency_conflict',
          message: 'Conflicting payload',
          httpStatus: 409,
        );
        await expectLater(doVote(), throwsA(isA<ApiException>()));
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], isNot(equals(key1)));
      });

      test('success clears', () async {
        await doVote();
        final key1 = repo.voteKeys.single!;

        await doVote();
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], isNot(equals(key1)));
      });

      test('choice change clears', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(
          doVote(choice: ApprovalVoteChoice.approve),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.voteKeys.single!;

        await doVote(choice: ApprovalVoteChoice.reject);
        expect(repo.voteKeys.length, 2);
        expect(repo.voteKeys[1], isNot(equals(key1)));
      });
    });

    // ── Write 3: cancelApproval ──────────────────────────────────────────────
    group('cancelApproval', () {
      Future<void> doCancel([String requestId = 'req-1']) async {
        await container
            .read(cancelApprovalControllerProvider.notifier)
            .cancel(requestId);
      }

      test('network_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], equals(key1));
      });

      test('502 keeps', () async {
        repo.failWith = const ApiException(
          code: 'bad_gateway',
          message: 'Bad gateway',
          httpStatus: 502,
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], equals(key1));
      });

      test('504 keeps', () async {
        repo.failWith = const ApiException(
          code: 'gateway_timeout',
          message: 'Gateway timeout',
          httpStatus: 504,
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], equals(key1));
      });

      test('invalid_response keeps', () async {
        repo.failWith = const ApiException(
          code: 'invalid_response',
          message: 'Malformed response',
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], equals(key1));
      });

      test('unknown_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'unknown_error',
          message: 'Unknown client error',
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], equals(key1));
      });

      test('400 clears', () async {
        repo.failWith = const ApiException(
          code: 'invalid_request',
          message: 'Invalid request',
          httpStatus: 400,
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], isNot(equals(key1)));
      });

      test('403/409 clears', () async {
        repo.failWith = const ApiException(
          code: 'forbidden',
          message: 'Forbidden',
          httpStatus: 403,
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], isNot(equals(key1)));
      });

      test('idempotency_conflict clears', () async {
        repo.failWith = const ApiException(
          code: 'idempotency_conflict',
          message: 'Conflicting payload',
          httpStatus: 409,
        );
        await expectLater(doCancel(), throwsA(isA<ApiException>()));
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], isNot(equals(key1)));
      });

      test('success clears', () async {
        await doCancel();
        final key1 = repo.cancelKeys.single!;

        await doCancel();
        expect(repo.cancelKeys.length, 2);
        expect(repo.cancelKeys[1], isNot(equals(key1)));
      });
    });

    // ── Write 4: executeApproval ─────────────────────────────────────────────
    group('executeApproval', () {
      Future<void> doExecute({
        String requestId = 'req-1',
        PaymentMethod? method = PaymentMethod.cash,
      }) async {
        await container
            .read(executeApprovalControllerProvider.notifier)
            .execute(requestId: requestId, method: method);
      }

      test('network_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], equals(key1));
      });

      test('502 keeps', () async {
        repo.failWith = const ApiException(
          code: 'bad_gateway',
          message: 'Bad gateway',
          httpStatus: 502,
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], equals(key1));
      });

      test('504 keeps', () async {
        repo.failWith = const ApiException(
          code: 'gateway_timeout',
          message: 'Gateway timeout',
          httpStatus: 504,
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], equals(key1));
      });

      test('invalid_response keeps', () async {
        repo.failWith = const ApiException(
          code: 'invalid_response',
          message: 'Malformed response',
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], equals(key1));
      });

      test('unknown_error keeps', () async {
        repo.failWith = const ApiException(
          code: 'unknown_error',
          message: 'Unknown client error',
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], equals(key1));
      });

      test('400 clears', () async {
        repo.failWith = const ApiException(
          code: 'invalid_approval_input',
          message: 'Invalid input',
          httpStatus: 400,
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], isNot(equals(key1)));
      });

      test('403/409 clears', () async {
        repo.failWith = const ApiException(
          code: 'already_executed',
          message: 'Already executed',
          httpStatus: 409,
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], isNot(equals(key1)));
      });

      test('idempotency_conflict clears', () async {
        repo.failWith = const ApiException(
          code: 'idempotency_conflict',
          message: 'Conflicting payload',
          httpStatus: 409,
        );
        await expectLater(doExecute(), throwsA(isA<ApiException>()));
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], isNot(equals(key1)));
      });

      test('success clears', () async {
        await doExecute();
        final key1 = repo.executeKeys.single!;

        await doExecute();
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], isNot(equals(key1)));
      });

      test('method change clears', () async {
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network error',
        );
        await expectLater(
          doExecute(method: PaymentMethod.cash),
          throwsA(isA<ApiException>()),
        );
        final key1 = repo.executeKeys.single!;

        await doExecute(method: PaymentMethod.esewa);
        expect(repo.executeKeys.length, 2);
        expect(repo.executeKeys[1], isNot(equals(key1)));
      });
    });
  });
}
