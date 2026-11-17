import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/idempotency_tracker.dart';

void main() {
  group('isUnknownOutcome', () {
    test(
      'returns true for network_error, invalid_response, and unknown_error',
      () {
        expect(
          isUnknownOutcome(
            const ApiException(
              code: 'network_error',
              message: 'Network failed',
            ),
          ),
          isTrue,
        );
        expect(
          isUnknownOutcome(
            const ApiException(
              code: 'invalid_response',
              message: 'Unparseable response',
            ),
          ),
          isTrue,
        );
        expect(
          isUnknownOutcome(
            const ApiException(
              code: 'unknown_error',
              message: 'Unknown failure',
            ),
          ),
          isTrue,
        );
      },
    );

    test('returns true for server 5xx statuses (500, 502, 503, 504)', () {
      for (final status in [500, 502, 503, 504, 599]) {
        expect(
          isUnknownOutcome(
            ApiException(
              code: 'server_error',
              message: 'Server error',
              httpStatus: status,
            ),
          ),
          isTrue,
        );
      }
    });

    test(
      'returns false for definitive 4xx rejections (400, 403, 404, 409, 422, 429)',
      () {
        for (final status in [400, 403, 404, 409, 422, 429]) {
          expect(
            isUnknownOutcome(
              ApiException(
                code: 'client_error',
                message: 'Client error',
                httpStatus: status,
              ),
            ),
            isFalse,
          );
        }
      },
    );

    test('returns false for idempotency_conflict (409)', () {
      expect(
        isUnknownOutcome(
          const ApiException(
            code: 'idempotency_conflict',
            message: 'Conflicting request payload for this idempotency key.',
            httpStatus: 409,
          ),
        ),
        isFalse,
      );
    });

    test('returns false for non-ApiException objects', () {
      expect(isUnknownOutcome(Exception('generic')), isFalse);
      expect(isUnknownOutcome('error string'), isFalse);
      expect(isUnknownOutcome(null), isFalse);
    });
  });

  group('IdempotencySlot', () {
    test('generates fresh key on initial request', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      final key1 = slot.getOrCreateKey('fp-1');
      expect(key1, equals('key-1'));
      expect(slot.key, equals('key-1'));
      expect(slot.fingerprint, equals('fp-1'));
      expect(slot.hasFailedNetwork, isFalse);
      expect(slot.hasUnknownOutcome, isFalse);
    });

    test('same fingerprint after unknown outcome reuses the key', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      final key1 = slot.getOrCreateKey('fp-1');
      slot.onUnknownOutcome();
      expect(slot.hasFailedNetwork, isTrue);
      expect(slot.hasUnknownOutcome, isTrue);

      final key2 = slot.getOrCreateKey('fp-1');
      expect(key2, equals(key1));
      expect(counter, equals(1));
    });

    test(
      'same fingerprint after onNetworkError backward-compat reuses the key',
      () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

        final key1 = slot.getOrCreateKey('fp-1');
        slot.onNetworkError();
        expect(slot.hasFailedNetwork, isTrue);

        final key2 = slot.getOrCreateKey('fp-1');
        expect(key2, equals(key1));
        expect(counter, equals(1));
      },
    );

    test('changed fingerprint after unknown outcome generates a new key', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      final key1 = slot.getOrCreateKey('fp-1');
      slot.onUnknownOutcome();

      final key2 = slot.getOrCreateKey('fp-2');
      expect(key2, isNot(equals(key1)));
      expect(key2, equals('key-2'));
      expect(slot.hasFailedNetwork, isFalse);
      expect(slot.hasUnknownOutcome, isFalse);
    });

    test('success (reset) discards the key', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      slot.getOrCreateKey('fp-1');
      slot.reset();

      expect(slot.key, isNull);
      expect(slot.fingerprint, isNull);
      expect(slot.hasFailedNetwork, isFalse);

      final key2 = slot.getOrCreateKey('fp-1');
      expect(key2, equals('key-2'));
    });

    test('non-network error (reset) discards the key', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      slot.getOrCreateKey('fp-1');
      slot.reset();

      expect(slot.key, isNull);
      final key2 = slot.getOrCreateKey('fp-1');
      expect(key2, equals('key-2'));
    });
  });

  group('IdempotencySlotMap', () {
    test('isolates slots by entity ID', () {
      var counter = 0;
      final map = IdempotencySlotMap(keyGenerator: () => 'key-${++counter}');

      final keyA = map.getOrCreateKey('entity-A', 'fp-A');
      final keyB = map.getOrCreateKey('entity-B', 'fp-B');
      expect(keyA, equals('key-1'));
      expect(keyB, equals('key-2'));

      map.onUnknownOutcome('entity-A');
      expect(map.getOrCreateKey('entity-A', 'fp-A'), equals('key-1'));
      expect(map.getOrCreateKey('entity-B', 'fp-B'), equals('key-3'));
    });

    test('reset removes only specified entity ID', () {
      var counter = 0;
      final map = IdempotencySlotMap(keyGenerator: () => 'key-${++counter}');

      map.getOrCreateKey('id-1', 'fp-1');
      map.getOrCreateKey('id-2', 'fp-2');

      map.reset('id-1');
      expect(map.hasKey('id-1'), isFalse);
      expect(map.hasKey('id-2'), isTrue);
    });

    test('resetAll clears all slots', () {
      final map = IdempotencySlotMap();
      map.getOrCreateKey('id-1', 'fp-1');
      map.getOrCreateKey('id-2', 'fp-2');
      map.resetAll();
      expect(map.hasKey('id-1'), isFalse);
      expect(map.hasKey('id-2'), isFalse);
    });
  });

  group('Five Write Operations Idempotency Lifecycle', () {
    // ── Write 1: recordTransaction (amount, title, note, date, method, kind) ──
    group('recordTransaction', () {
      String fp({
        String kind = 'expense',
        int amountPaisa = 25000,
        String date = '2026-11-15',
        String title = 'Stationery',
        String note = 'Pens',
        String method = 'cash',
      }) => '$kind|$amountPaisa|$date|$title|$note|$method';

      test('network_error keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('502 keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'bad_gateway',
            message: 'Bad gateway',
            httpStatus: 502,
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('504 keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'gateway_timeout',
            message: 'Gateway timeout',
            httpStatus: 504,
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('invalid_response keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'invalid_response',
            message: 'Malformed JSON',
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('unknown_error keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'unknown_error',
            message: 'Unexpected client state',
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('400 clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'invalid_transaction_input',
            message: 'Invalid input',
            httpStatus: 400,
          ),
        );
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('409 clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'insufficient_balance',
            message: 'Insufficient balance',
            httpStatus: 409,
          ),
        );
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('idempotency_conflict clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'idempotency_conflict',
            message: 'Conflicting request payload for this idempotency key.',
            httpStatus: 409,
          ),
        );
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('success clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.reset();
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('input change clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');
        final k1 = slot.getOrCreateKey(fp(amountPaisa: 25000));
        slot.onError(
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(slot.getOrCreateKey(fp(amountPaisa: 30000)), isNot(equals(k1)));
      });
    });

    // ── Write 2: reverseTransaction (reason) ──────────────────────────────────
    group('reverseTransaction', () {
      test('network_error keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), equals(k1));
      });

      test('502 keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'bad_gateway',
            message: 'Bad gateway',
            httpStatus: 502,
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), equals(k1));
      });

      test('504 keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'gateway_timeout',
            message: 'Gateway timeout',
            httpStatus: 504,
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), equals(k1));
      });

      test('invalid_response keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'invalid_response',
            message: 'Malformed JSON',
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), equals(k1));
      });

      test('unknown_error keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'unknown_error',
            message: 'Unexpected client error',
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), equals(k1));
      });

      test('400 clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'transaction_not_reversible',
            message: 'Not reversible',
            httpStatus: 400,
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), isNot(equals(k1)));
      });

      test('409 clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'transaction_already_reversed',
            message: 'Already reversed',
            httpStatus: 409,
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), isNot(equals(k1)));
      });

      test('idempotency_conflict clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(
            code: 'idempotency_conflict',
            message: 'Conflicting request payload for this idempotency key.',
            httpStatus: 409,
          ),
        );
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), isNot(equals(k1)));
      });

      test('success clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.reset('tx-1');
        expect(map.getOrCreateKey('tx-1', 'Wrong amount'), isNot(equals(k1)));
      });

      test('input change clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');
        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onError(
          'tx-1',
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(
          map.getOrCreateKey('tx-1', 'Duplicate entry'),
          isNot(equals(k1)),
        );
      });
    });

    // ── Write 3: submitPayment (period, method, reference, note) ──────────────
    group('submitPayment', () {
      String fp({
        String periodId = '2026-11',
        String method = 'esewa',
        String reference = 'REF-1234',
        String note = 'Monthly due',
      }) => '$periodId|$method|$reference|$note';

      test('network_error keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('502 keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'bad_gateway',
            message: 'Bad gateway',
            httpStatus: 502,
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('504 keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'gateway_timeout',
            message: 'Gateway timeout',
            httpStatus: 504,
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('invalid_response keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'invalid_response',
            message: 'Malformed JSON',
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('unknown_error keeps', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'unknown_error',
            message: 'Unexpected client error',
          ),
        );
        expect(slot.getOrCreateKey(fp()), equals(k1));
      });

      test('400 clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'invalid_payment_input',
            message: 'Invalid payment input',
            httpStatus: 400,
          ),
        );
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('409 clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'already_submitted',
            message: 'Already submitted',
            httpStatus: 409,
          ),
        );
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('idempotency_conflict clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.onError(
          const ApiException(
            code: 'idempotency_conflict',
            message: 'Conflicting request payload for this idempotency key.',
            httpStatus: 409,
          ),
        );
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('success clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp());
        slot.reset();
        expect(slot.getOrCreateKey(fp()), isNot(equals(k1)));
      });

      test('input change clears', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');
        final k1 = slot.getOrCreateKey(fp(reference: 'REF-1111'));
        slot.onError(
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(
          slot.getOrCreateKey(fp(reference: 'REF-2222')),
          isNot(equals(k1)),
        );
      });
    });

    // ── Write 4: rejectPayment (reason, note) ─────────────────────────────────
    group('rejectPayment', () {
      test('network_error keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          equals(k1),
        );
      });

      test('502 keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'bad_gateway',
            message: 'Bad gateway',
            httpStatus: 502,
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          equals(k1),
        );
      });

      test('504 keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'gateway_timeout',
            message: 'Gateway timeout',
            httpStatus: 504,
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          equals(k1),
        );
      });

      test('invalid_response keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'invalid_response',
            message: 'Malformed JSON',
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          equals(k1),
        );
      });

      test('unknown_error keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'unknown_error',
            message: 'Unexpected client error',
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          equals(k1),
        );
      });

      test('400 clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'invalid_review_input',
            message: 'Invalid review input',
            httpStatus: 400,
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          isNot(equals(k1)),
        );
      });

      test('409 clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'already_reviewed',
            message: 'Already reviewed',
            httpStatus: 409,
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          isNot(equals(k1)),
        );
      });

      test('idempotency_conflict clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'idempotency_conflict',
            message: 'Conflicting request payload for this idempotency key.',
            httpStatus: 409,
          ),
        );
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50'),
          isNot(equals(k1)),
        );
      });

      test('success clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short');
        map.reset('sub-1');
        expect(
          map.getOrCreateKey('sub-1', 'wrongAmount|Short'),
          isNot(equals(k1)),
        );
      });

      test('input change clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Check slip');
        map.onError(
          'sub-1',
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(
          map.getOrCreateKey('sub-1', 'referenceNotFound|Check slip'),
          isNot(equals(k1)),
        );
      });
    });

    // ── Write 5: verifyPayment (submissionId) ─────────────────────────────────
    group('verifyPayment', () {
      test('network_error keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), equals(k1));
      });

      test('502 keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'bad_gateway',
            message: 'Bad gateway',
            httpStatus: 502,
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), equals(k1));
      });

      test('504 keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'gateway_timeout',
            message: 'Gateway timeout',
            httpStatus: 504,
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), equals(k1));
      });

      test('invalid_response keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'invalid_response',
            message: 'Malformed JSON',
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), equals(k1));
      });

      test('unknown_error keeps', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'unknown_error',
            message: 'Unexpected client error',
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), equals(k1));
      });

      test('400 clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'invalid_payment_input',
            message: 'Invalid payment input',
            httpStatus: 400,
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), isNot(equals(k1)));
      });

      test('409 clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'already_reviewed',
            message: 'Already reviewed',
            httpStatus: 409,
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), isNot(equals(k1)));
      });

      test('idempotency_conflict clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(
            code: 'idempotency_conflict',
            message: 'Conflicting request payload for this idempotency key.',
            httpStatus: 409,
          ),
        );
        expect(map.getOrCreateKey('sub-1', 'sub-1'), isNot(equals(k1)));
      });

      test('success clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.reset('sub-1');
        expect(map.getOrCreateKey('sub-1', 'sub-1'), isNot(equals(k1)));
      });

      test('input change clears', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');
        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onError(
          'sub-1',
          const ApiException(code: 'network_error', message: 'Network failed'),
        );
        expect(map.getOrCreateKey('sub-2', 'sub-2'), isNot(equals(k1)));
      });
    });
  });
}
