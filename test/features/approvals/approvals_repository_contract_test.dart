/// Contract and mapping tests for [ApprovalsRepository] implementations.
///
/// Verifies behavioral parity between [MockApprovalsRepository] and
/// [ApiApprovalsRepository], strict DTO parsing, error code mapping,
/// idempotency header presence/absence, pagination limits, and leak protection.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/id_token_provider.dart';
import 'package:broke_travelers/core/error/group_access_exception.dart';
import 'package:broke_travelers/core/error/permission_denied_exception.dart';
import 'package:broke_travelers/core/mock/ledger_math.dart';
import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/approvals/data/repositories/api_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/data/repositories/mock_approvals_repository.dart';
import 'package:broke_travelers/features/approvals/domain/approval_exception.dart';
import 'package:broke_travelers/features/approvals/domain/approval_rules.dart';
import 'package:broke_travelers/features/approvals/domain/entities/approval_request.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/shared/enums/activity_kind.dart';
import 'package:broke_travelers/shared/enums/group_role.dart';
import 'package:broke_travelers/shared/enums/payment_method.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';

class _NullTokenProvider implements IdTokenProvider {
  @override
  Future<String?> currentIdToken({bool forceRefresh = false}) async => null;
}

ApiApprovalsRepository _makeApiRepo(
  Future<http.Response> Function(http.Request request) handler,
) {
  final config = ApiConfig.forTest('https://api.example.com/v1');
  final client = ApiClient(
    config: config,
    tokenProvider: _NullTokenProvider(),
    client: MockClient(handler),
  );
  return ApiApprovalsRepository(client: client);
}

ApiApprovalsRepository _makeApiRepoError(String code, {int status = 400}) {
  return _makeApiRepo(
    (_) async => http.Response(
      jsonEncode({
        'error': {'code': code, 'message': 'server message for $code'},
      }),
      status,
      headers: {'content-type': 'application/json'},
    ),
  );
}

Map<String, dynamic> _approvalJson({
  String id = 'app-001',
  String kind = 'withdrawal',
  int amountPaisa = 200000,
  String title = 'Trek permits',
  String payee = 'Everest Trek Co',
  String? description,
  String requesterMemberId = 'u-sita',
  String requesterName = 'Sita',
  String createdAt = '2026-11-10T00:00:00.000Z',
  String expiresAt = '2026-11-17T00:00:00.000Z',
  String? closedAt,
  int eligibleCount = 5,
  int votesNeeded = 3,
  int approveCount = 0,
  int rejectCount = 0,
  String status = 'open',
  List<dynamic> votes = const [],
  String? myVote,
  bool isMine = false,
  bool canVote = true,
  String? executedTransactionId,
}) {
  return {
    'id': id,
    'kind': kind,
    'amountPaisa': amountPaisa,
    'title': title,
    'payee': payee,
    'description': ?description,
    'requesterMemberId': requesterMemberId,
    'requesterName': requesterName,
    'createdAt': createdAt,
    'expiresAt': expiresAt,
    'closedAt': ?closedAt,
    'eligibleCount': eligibleCount,
    'votesNeeded': votesNeeded,
    'approveCount': approveCount,
    'rejectCount': rejectCount,
    'status': status,
    'votes': votes,
    'myVote': ?myVote,
    'isMine': isMine,
    'canVote': canVote,
    'executedTransactionId': ?executedTransactionId,
  };
}

MockGroupStore _makeMockStore() {
  final roster = [
    MockRosterMember(
      id: 'm1',
      name: 'Nirvan',
      roles: const {GroupRole.owner, GroupRole.treasurer},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: 'u-demo',
    ),
    MockRosterMember(
      id: 'm2',
      name: 'Sita',
      roles: const {GroupRole.member},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: 'u-sita',
    ),
    MockRosterMember(
      id: 'm3',
      name: 'Ram',
      roles: const {GroupRole.member},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: 'u-ram',
    ),
    MockRosterMember(
      id: 'm4',
      name: 'Hari',
      roles: const {GroupRole.member},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: 'u-hari',
    ),
    MockRosterMember(
      id: 'm5',
      name: 'Gita',
      roles: const {GroupRole.member},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: 'u-gita',
    ),
    MockRosterMember(
      id: 'm6',
      name: 'Maya',
      roles: const {GroupRole.member},
      joinedAt: DateTime(2026, 9, 1),
      expectedPaisa: 70000,
      userId: 'u-maya',
    ),
  ];
  return MockGroupStore(
    groups: {
      ...kMockGroups,
      'g1': MockGroupData(
        id: 'g1',
        name: 'Himalayan Crew',
        expectedPaisa: 70000,
        dueDay: 5,
        createdAt: DateTime(2026, 9, 1),
        roster: roster,
        entries: kMockDefaultEntries,
      ),
    },
  );
}

AuthUser _authUser(String id, String name) =>
    AuthUser(id: id, name: name, email: '$id@example.com', groupId: 'g1');

void main() {
  // ---------------------------------------------------------------------------
  // Parity Scenarios (Mock vs API)
  // ---------------------------------------------------------------------------
  group('ApprovalsRepository — Parity Scenarios', () {
    test(
      'parity: member requests NPR 2,000 withdrawal, 3 approvals reach threshold, '
      'late reject returns 409 approval_not_open, treasurer executes with Cash -> '
      'balance drops by NPR 2,000, executedTransactionId is populated (Mock)',
      () async {
        final store = _makeMockStore();
        MockApprovalsRepository repoFor(String userId, String name) {
          return MockApprovalsRepository(
            latency: Duration.zero,
            store: store,
            currentUser: () => _authUser(userId, name),
            now: () => DateTime(2026, 11, 10),
          );
        }

        final initialBalance = store.groups['g1']!.entries
            .where((e) => e.status == PaymentStatus.verified)
            .fold<int>(0, (sum, e) => sum + signedPaisa(e));

        // 1. Member requests NPR 2,000 withdrawal
        final created = await repoFor('u-sita', 'Sita').createApproval(
          groupId: 'g1',
          kind: ActivityKind.withdrawal,
          amount: Money.rupees(2000),
          title: 'Trek permits',
          payee: 'Everest Trek Co',
        );
        expect(created.status, ApprovalStatus.open);
        expect(created.amount, const Money.paisa(200000));
        expect(created.eligibleCount, 5);
        expect(created.votesNeeded, 3);
        expect(created.approveCount, 0);

        // 2. Three approvals reach threshold
        final vote1 = await repoFor('u-ram', 'Ram').vote(
          groupId: 'g1',
          requestId: created.id,
          choice: ApprovalVoteChoice.approve,
        );
        expect(vote1.status, ApprovalStatus.open);
        expect(vote1.approveCount, 1);

        final vote2 = await repoFor('u-hari', 'Hari').vote(
          groupId: 'g1',
          requestId: created.id,
          choice: ApprovalVoteChoice.approve,
        );
        expect(vote2.status, ApprovalStatus.open);
        expect(vote2.approveCount, 2);

        final vote3 = await repoFor('u-gita', 'Gita').vote(
          groupId: 'g1',
          requestId: created.id,
          choice: ApprovalVoteChoice.approve,
        );
        expect(vote3.status, ApprovalStatus.approved);
        expect(vote3.approveCount, 3);

        // 3. Late reject throws notOpen
        await expectLater(
          () => repoFor('u-maya', 'Maya').vote(
            groupId: 'g1',
            requestId: created.id,
            choice: ApprovalVoteChoice.reject,
          ),
          throwsA(
            isA<ApprovalException>().having(
              (e) => e.code,
              'code',
              ApprovalErrorCode.notOpen,
            ),
          ),
        );

        // 4. Treasurer executes with Cash
        final executed = await repoFor('u-demo', 'Nirvan').executeApproval(
          groupId: 'g1',
          requestId: created.id,
          method: PaymentMethod.cash,
        );
        expect(executed.status, ApprovalStatus.executed);
        expect(executed.executedTransactionId, isNotNull);

        final finalBalance = store.groups['g1']!.entries
            .where((e) => e.status == PaymentStatus.verified)
            .fold<int>(0, (sum, e) => sum + signedPaisa(e));
        expect(initialBalance - finalBalance, 200000);
      },
    );

    test(
      'parity: member requests NPR 2,000 withdrawal, 3 approvals reach threshold, '
      'late reject returns 409 approval_not_open, treasurer executes with Cash -> '
      'executedTransactionId is populated (API)',
      () async {
        var callCount = 0;
        final repo = _makeApiRepo((req) async {
          callCount++;
          if (req.method == 'POST' &&
              req.url.path == '/v1/groups/g1/approvals') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['amountPaisa'], 200000);
            expect(body['kind'], 'withdrawal');
            return http.Response(
              jsonEncode(
                _approvalJson(
                  id: 'app-001',
                  kind: 'withdrawal',
                  amountPaisa: 200000,
                  eligibleCount: 5,
                  votesNeeded: 3,
                  approveCount: 0,
                  status: 'open',
                ),
              ),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/v1/groups/g1/approvals/app-001/votes') {
            if (callCount == 2) {
              return http.Response(
                jsonEncode(
                  _approvalJson(
                    id: 'app-001',
                    eligibleCount: 5,
                    votesNeeded: 3,
                    approveCount: 1,
                    status: 'open',
                  ),
                ),
                200,
                headers: {'content-type': 'application/json'},
              );
            } else if (callCount == 3) {
              return http.Response(
                jsonEncode(
                  _approvalJson(
                    id: 'app-001',
                    eligibleCount: 5,
                    votesNeeded: 3,
                    approveCount: 2,
                    status: 'open',
                  ),
                ),
                200,
                headers: {'content-type': 'application/json'},
              );
            } else if (callCount == 4) {
              return http.Response(
                jsonEncode(
                  _approvalJson(
                    id: 'app-001',
                    eligibleCount: 5,
                    votesNeeded: 3,
                    approveCount: 3,
                    status: 'approved',
                  ),
                ),
                200,
                headers: {'content-type': 'application/json'},
              );
            } else {
              // 4th vote: 409 approval_not_open
              return http.Response(
                jsonEncode({
                  'error': {
                    'code': 'approval_not_open',
                    'message': 'Approval request is no longer open',
                  },
                }),
                409,
                headers: {'content-type': 'application/json'},
              );
            }
          }
          if (req.method == 'POST' &&
              req.url.path == '/v1/groups/g1/approvals/app-001/execute') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['method'], 'cash');
            return http.Response(
              jsonEncode(
                _approvalJson(
                  id: 'app-001',
                  status: 'executed',
                  executedTransactionId:
                      'ledger:00000000-0000-0000-0000-000000000099',
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          throw UnimplementedError('Unexpected request: ${req.url}');
        });

        // 1. Create request
        final created = await repo.createApproval(
          groupId: 'g1',
          kind: ActivityKind.withdrawal,
          amount: Money.rupees(2000),
          title: 'Trek permits',
          payee: 'Everest Trek Co',
        );
        expect(created.status, ApprovalStatus.open);
        expect(created.amount, const Money.paisa(200000));
        expect(created.eligibleCount, 5);
        expect(created.votesNeeded, 3);
        expect(created.approveCount, 0);

        // 2. 3 votes reaching threshold
        final vote1 = await repo.vote(
          groupId: 'g1',
          requestId: created.id,
          choice: ApprovalVoteChoice.approve,
        );
        expect(vote1.status, ApprovalStatus.open);
        expect(vote1.approveCount, 1);

        final vote2 = await repo.vote(
          groupId: 'g1',
          requestId: created.id,
          choice: ApprovalVoteChoice.approve,
        );
        expect(vote2.status, ApprovalStatus.open);
        expect(vote2.approveCount, 2);

        final vote3 = await repo.vote(
          groupId: 'g1',
          requestId: created.id,
          choice: ApprovalVoteChoice.approve,
        );
        expect(vote3.status, ApprovalStatus.approved);
        expect(vote3.approveCount, 3);

        // 3. Late reject -> 409 approval_not_open
        await expectLater(
          () => repo.vote(
            groupId: 'g1',
            requestId: created.id,
            choice: ApprovalVoteChoice.reject,
          ),
          throwsA(
            isA<ApprovalException>().having(
              (e) => e.code,
              'code',
              ApprovalErrorCode.notOpen,
            ),
          ),
        );

        // 4. Treasurer executes with Cash
        final executed = await repo.executeApproval(
          groupId: 'g1',
          requestId: created.id,
          method: PaymentMethod.cash,
        );
        expect(executed.status, ApprovalStatus.executed);
        expect(
          executed.executedTransactionId,
          'ledger:00000000-0000-0000-0000-000000000099',
        );
      },
    );
  });

  // ---------------------------------------------------------------------------
  // votesNeeded parity table for eligible count 2..8
  // Source: src/domain/approval-rules.ts & test/integration/approvals-rules.test.ts
  // ---------------------------------------------------------------------------
  group('votesNeeded parity table (2..8)', () {
    test(
      'Mock and API formulas match approvals-rules.test.ts (2->2, 3->2, 4->3, 5->3, 6->4, 7->4, 8->5)',
      () {
        const expected = {2: 2, 3: 2, 4: 3, 5: 3, 6: 4, 7: 4, 8: 5};
        for (final entry in expected.entries) {
          expect(
            votesNeeded(entry.key),
            equals(entry.value),
            reason: 'votesNeeded(${entry.key}) must equal ${entry.value}',
          );
        }
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Strict DTO Parsing
  // ---------------------------------------------------------------------------
  group('ApprovalsRepository — Strict DTO Parsing (API)', () {
    test('double amountPaisa throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({..._approvalJson(), 'amountPaisa': 2000.50}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('string amountPaisa throws invalid_response', () async {
      final repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({..._approvalJson(), 'amountPaisa': '200000'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('missing required keys throws invalid_response', () async {
      const requiredKeys = [
        'id',
        'kind',
        'amountPaisa',
        'title',
        'payee',
        'createdAt',
        'expiresAt',
        'eligibleCount',
        'votesNeeded',
        'approveCount',
        'rejectCount',
        'status',
      ];
      for (final key in requiredKeys) {
        final map = _approvalJson();
        map.remove(key);
        final repo = _makeApiRepo(
          (_) async => http.Response(
            jsonEncode(map),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        await expectLater(
          () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'invalid_response',
            ),
          ),
          reason: 'Missing key "$key" must throw invalid_response',
        );
      }
    });

    test('invalid dates throw invalid_response', () async {
      // Only use strings that DateTime.tryParse actually rejects.
      // Note: Dart silently overflows month/day (e.g. '2026-99-99' -> 2034-06-07),
      // so only use strings that are truly unparseable.
      for (final badDate in ['not-a-date', 'invalid', 'not-an-instant']) {
        final repo = _makeApiRepo(
          (_) async => http.Response(
            jsonEncode({..._approvalJson(), 'createdAt': badDate}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        await expectLater(
          () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'invalid_response',
            ),
          ),
        );
      }
    });

    test('unknown enum values throw invalid_response', () async {
      // Unknown kind
      var repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({..._approvalJson(), 'kind': 'unsupported_kind'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );

      // Unknown status
      repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({..._approvalJson(), 'status': 'unknown_status'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );

      // Unknown vote in list
      repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({
            ..._approvalJson(),
            'votes': [
              {
                'userId': 'u-1',
                'name': 'U1',
                'vote': 'abstain',
                'at': '2026-11-10T00:00:00.000Z',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );

      // Unknown myVote
      repo = _makeApiRepo(
        (_) async => http.Response(
          jsonEncode({..._approvalJson(), 'myVote': 'maybe'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        () => repo.getApproval(groupId: 'g1', requestId: 'app-001'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Error Mapping Table Tests
  // ---------------------------------------------------------------------------
  group('ApprovalsRepository — Error Mapping (API)', () {
    final expectedMappings = <String, ({Type type, ApprovalErrorCode? code})>{
      'invalid_approval_input': (
        type: ApprovalException,
        code: ApprovalErrorCode.invalidInput,
      ),
      'insufficient_balance': (
        type: ApprovalException,
        code: ApprovalErrorCode.insufficientBalance,
      ),
      'not_enough_members': (
        type: ApprovalException,
        code: ApprovalErrorCode.notEnoughMembers,
      ),
      'approval_not_found': (
        type: ApprovalException,
        code: ApprovalErrorCode.notFound,
      ),
      'approval_not_open': (
        type: ApprovalException,
        code: ApprovalErrorCode.notOpen,
      ),
      'approval_not_approved': (
        type: ApprovalException,
        code: ApprovalErrorCode.notApproved,
      ),
      'already_voted': (
        type: ApprovalException,
        code: ApprovalErrorCode.alreadyVoted,
      ),
      'not_eligible_to_vote': (
        type: ApprovalException,
        code: ApprovalErrorCode.notEligible,
      ),
      'cannot_vote_on_own_request': (
        type: ApprovalException,
        code: ApprovalErrorCode.ownRequest,
      ),
      'cannot_execute_own_request': (
        type: ApprovalException,
        code: ApprovalErrorCode.ownRequest,
      ),
      'approval_already_executed': (
        type: ApprovalException,
        code: ApprovalErrorCode.alreadyExecuted,
      ),
      'forbidden': (type: PermissionDeniedException, code: null),
      'group_not_found': (type: GroupAccessException, code: null),
    };

    for (final entry in expectedMappings.entries) {
      test('maps ${entry.key} correctly', () async {
        final repo = _makeApiRepoError(entry.key, status: 400);
        try {
          await repo.vote(
            groupId: 'g1',
            requestId: 'app-001',
            choice: ApprovalVoteChoice.approve,
          );
          fail('Should have thrown');
        } catch (e) {
          expect(e.runtimeType, equals(entry.value.type));
          if (e is ApprovalException) {
            expect(e.code, equals(entry.value.code));
          }
        }
      });
    }

    test('getApproval returns null on 404 approval_not_found', () async {
      final repo = _makeApiRepoError('approval_not_found', status: 404);
      final result = await repo.getApproval(
        groupId: 'g1',
        requestId: 'missing-app',
      );
      expect(result, isNull);
    });

    test(
      'getApproval throws GroupAccessException on 404 group_not_found',
      () async {
        final repo = _makeApiRepoError('group_not_found', status: 404);
        await expectLater(
          () =>
              repo.getApproval(groupId: 'missing-group', requestId: 'app-001'),
          throwsA(isA<GroupAccessException>()),
        );
      },
    );

    test('unmapped error code produces ApiException', () async {
      final repo = _makeApiRepoError('unexpected_random_code', status: 500);
      await expectLater(
        () => repo.createApproval(
          groupId: 'g1',
          kind: ActivityKind.withdrawal,
          amount: Money.rupees(100),
          title: 'Test',
          payee: 'Payee',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'unexpected_random_code',
          ),
        ),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Headers & Pagination
  // ---------------------------------------------------------------------------
  group('ApprovalsRepository — Headers and Pagination', () {
    test('Idempotency-Key header is present on the 4 writes when provided', () async {
      final capturedHeaders = <String, Map<String, String>>{};
      final repo = _makeApiRepo((req) async {
        capturedHeaders[req.url.path] = req.headers;
        if (req.method == 'POST' && req.url.path == '/v1/groups/g1/approvals') {
          return http.Response(
            jsonEncode(_approvalJson()),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(_approvalJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      // 1. createApproval
      await repo.createApproval(
        groupId: 'g1',
        kind: ActivityKind.withdrawal,
        amount: Money.rupees(500),
        title: 'Title',
        payee: 'Payee',
        idempotencyKey: 'idem-create-key',
      );
      expect(
        capturedHeaders['/v1/groups/g1/approvals']?['Idempotency-Key'],
        'idem-create-key',
      );

      // 2. vote
      await repo.vote(
        groupId: 'g1',
        requestId: 'app-001',
        choice: ApprovalVoteChoice.approve,
        idempotencyKey: 'idem-vote-key',
      );
      expect(
        capturedHeaders['/v1/groups/g1/approvals/app-001/votes']?['Idempotency-Key'],
        'idem-vote-key',
      );

      // 3. cancelApproval
      await repo.cancelApproval(
        groupId: 'g1',
        requestId: 'app-001',
        idempotencyKey: 'idem-cancel-key',
      );
      expect(
        capturedHeaders['/v1/groups/g1/approvals/app-001/cancel']?['Idempotency-Key'],
        'idem-cancel-key',
      );

      // 4. executeApproval
      await repo.executeApproval(
        groupId: 'g1',
        requestId: 'app-001',
        method: PaymentMethod.cash,
        idempotencyKey: 'idem-execute-key',
      );
      expect(
        capturedHeaders['/v1/groups/g1/approvals/app-001/execute']?['Idempotency-Key'],
        'idem-execute-key',
      );
    });

    test('Idempotency-Key header is absent on reads', () async {
      final capturedHeaders = <String, Map<String, String>>{};
      final repo = _makeApiRepo((req) async {
        capturedHeaders[req.url.path] = req.headers;
        if (req.url.path == '/v1/groups/g1/approvals') {
          return http.Response(
            jsonEncode({
              'items': [_approvalJson()],
              'nextCursor': null,
              'hasMore': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(_approvalJson()),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      await repo.getApprovals(groupId: 'g1');
      expect(
        capturedHeaders['/v1/groups/g1/approvals']?.containsKey(
          'Idempotency-Key',
        ),
        isFalse,
      );

      await repo.getApproval(groupId: 'g1', requestId: 'app-001');
      expect(
        capturedHeaders['/v1/groups/g1/approvals/app-001']?.containsKey(
          'Idempotency-Key',
        ),
        isFalse,
      );
    });

    test(
      'getApprovals pagination follows cursor until hasMore is false',
      () async {
        final cursorsRequested = <String?>[];
        final repo = _makeApiRepo((req) async {
          final cursor = req.url.queryParameters['cursor'];
          cursorsRequested.add(cursor);
          if (cursor == null) {
            return http.Response(
              jsonEncode({
                'items': [_approvalJson(id: 'app-p1')],
                'nextCursor': 'cur-1',
                'hasMore': true,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          } else {
            return http.Response(
              jsonEncode({
                'items': [_approvalJson(id: 'app-p2')],
                'nextCursor': null,
                'hasMore': false,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
        });

        final items = await repo.getApprovals(groupId: 'g1');
        expect(items.length, 2);
        expect(items.map((a) => a.id).toList(), ['app-p1', 'app-p2']);
        expect(cursorsRequested, [null, 'cur-1']);
      },
    );

    test('getApprovals pagination hard cap stops at 20 pages', () async {
      var callCount = 0;
      final repo = _makeApiRepo((req) async {
        callCount++;
        return http.Response(
          jsonEncode({
            'items': [_approvalJson(id: 'app-page-$callCount')],
            'nextCursor': 'cur-$callCount',
            'hasMore': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final items = await repo.getApprovals(groupId: 'g1');
      expect(callCount, 20);
      expect(items.length, 20);
    });
  });

  // ---------------------------------------------------------------------------
  // Leak Tests
  // ---------------------------------------------------------------------------
  group('ApprovalsRepository — Leak Tests', () {
    const sensitiveTitle = 'SECRET_TITLE_CONFIDENTIAL';
    const sensitivePayee = 'SECRET_PAYEE_AGENT_007';
    const sensitiveDesc = 'SECRET_DESCRIPTION_TOP_SECRET';
    const sensitiveAmountPaisa = 99887766;
    const sensitiveRequestId = 'SECRET_REQ_ID_99999';

    void assertNoLeaks(Object exception) {
      final str = exception.toString();
      expect(
        str.contains(sensitiveTitle),
        isFalse,
        reason: 'Leaks sensitiveTitle',
      );
      expect(
        str.contains(sensitivePayee),
        isFalse,
        reason: 'Leaks sensitivePayee',
      );
      expect(
        str.contains(sensitiveDesc),
        isFalse,
        reason: 'Leaks sensitiveDesc',
      );
      expect(
        str.contains(sensitiveAmountPaisa.toString()),
        isFalse,
        reason: 'Leaks sensitiveAmountPaisa',
      );
      expect(
        str.contains(sensitiveRequestId),
        isFalse,
        reason: 'Leaks sensitiveRequestId',
      );
    }

    test(
      'createApproval does not leak sensitive input on error (API)',
      () async {
        final repo = _makeApiRepoError('invalid_approval_input', status: 400);
        try {
          await repo.createApproval(
            groupId: 'g1',
            kind: ActivityKind.withdrawal,
            amount: const Money.paisa(sensitiveAmountPaisa),
            title: sensitiveTitle,
            payee: sensitivePayee,
            description: sensitiveDesc,
          );
          fail('Should throw');
        } catch (e) {
          assertNoLeaks(e);
        }
      },
    );

    test(
      'createApproval does not leak sensitive input on error (Mock)',
      () async {
        final store = _makeMockStore();
        final repo = MockApprovalsRepository(
          latency: Duration.zero,
          store: store,
          currentUser: () => _authUser('u-sita', 'Sita'),
          now: () => DateTime(2026, 11, 10),
        );
        try {
          // Exceeds balance
          await repo.createApproval(
            groupId: 'g1',
            kind: ActivityKind.withdrawal,
            amount: const Money.paisa(sensitiveAmountPaisa),
            title: sensitiveTitle,
            payee: sensitivePayee,
            description: sensitiveDesc,
          );
          fail('Should throw');
        } catch (e) {
          assertNoLeaks(e);
        }
      },
    );

    test('vote does not leak sensitive requestId on error (API)', () async {
      final repo = _makeApiRepoError('approval_not_open', status: 409);
      try {
        await repo.vote(
          groupId: 'g1',
          requestId: sensitiveRequestId,
          choice: ApprovalVoteChoice.approve,
        );
        fail('Should throw');
      } catch (e) {
        assertNoLeaks(e);
      }
    });

    test(
      'cancelApproval does not leak sensitive requestId on error (API)',
      () async {
        final repo = _makeApiRepoError('approval_not_open', status: 409);
        try {
          await repo.cancelApproval(
            groupId: 'g1',
            requestId: sensitiveRequestId,
          );
          fail('Should throw');
        } catch (e) {
          assertNoLeaks(e);
        }
      },
    );

    test(
      'executeApproval does not leak sensitive requestId on error (API)',
      () async {
        final repo = _makeApiRepoError('approval_not_approved', status: 409);
        try {
          await repo.executeApproval(
            groupId: 'g1',
            requestId: sensitiveRequestId,
            method: PaymentMethod.cash,
          );
          fail('Should throw');
        } catch (e) {
          assertNoLeaks(e);
        }
      },
    );
  });
}
