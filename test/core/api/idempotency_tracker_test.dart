import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/core/api/idempotency_tracker.dart';

void main() {
  group('IdempotencySlot', () {
    test('generates fresh key on initial request', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      final key1 = slot.getOrCreateKey('fp-1');
      expect(key1, equals('key-1'));
      expect(slot.key, equals('key-1'));
      expect(slot.fingerprint, equals('fp-1'));
      expect(slot.hasFailedNetwork, isFalse);
    });

    test('same fingerprint after network_error reuses the key', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      final key1 = slot.getOrCreateKey('fp-1');
      slot.onNetworkError();
      expect(slot.hasFailedNetwork, isTrue);

      final key2 = slot.getOrCreateKey('fp-1');
      expect(key2, equals(key1));
      expect(counter, equals(1));
    });

    test('changed fingerprint after network_error generates a new key', () {
      var counter = 0;
      final slot = IdempotencySlot(keyGenerator: () => 'key-${++counter}');

      final key1 = slot.getOrCreateKey('fp-1');
      slot.onNetworkError();

      final key2 = slot.getOrCreateKey('fp-2');
      expect(key2, isNot(equals(key1)));
      expect(key2, equals('key-2'));
      expect(slot.hasFailedNetwork, isFalse);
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
      // On non-network error, slot is reset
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

      map.onNetworkError('entity-A');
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

      test('same input after network_error -> same key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp());
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp());
        expect(k2, equals(k1));
      });

      test('changed amount -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp(amountPaisa: 25000));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(amountPaisa: 30000));
        expect(k2, isNot(equals(k1)));
      });

      test('changed title -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp(title: 'Stationery'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(title: 'Books'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed note -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp(note: 'Pens'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(note: 'Markers'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed date -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp(date: '2026-11-15'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(date: '2026-11-16'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed method -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp(method: 'cash'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(method: 'esewa'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed kind -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp(kind: 'expense'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(kind: 'interest'));
        expect(k2, isNot(equals(k1)));
      });

      test('success -> discarded', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp());
        slot.reset();
        final k2 = slot.getOrCreateKey(fp());
        expect(k2, isNot(equals(k1)));
      });

      test('non-network error -> discarded', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'rec-${++counter}');

        final k1 = slot.getOrCreateKey(fp());
        const ex = ApiException(code: 'forbidden', message: 'Forbidden');
        if (ex.code != 'network_error') slot.reset();
        final k2 = slot.getOrCreateKey(fp());
        expect(k2, isNot(equals(k1)));
      });
    });

    // ── Write 2: reverseTransaction (reason) ──────────────────────────────────
    group('reverseTransaction', () {
      test('same reason after network_error -> same key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');

        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onNetworkError('tx-1');
        final k2 = map.getOrCreateKey('tx-1', 'Wrong amount');
        expect(k2, equals(k1));
      });

      test('changed reason -> new key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');

        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.onNetworkError('tx-1');
        final k2 = map.getOrCreateKey('tx-1', 'Duplicate entry');
        expect(k2, isNot(equals(k1)));
      });

      test('success -> discarded', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');

        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        map.reset('tx-1');
        final k2 = map.getOrCreateKey('tx-1', 'Wrong amount');
        expect(k2, isNot(equals(k1)));
      });

      test('non-network error -> discarded', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rev-${++counter}');

        final k1 = map.getOrCreateKey('tx-1', 'Wrong amount');
        const ex = ApiException(
          code: 'transaction_not_reversible',
          message: 'Not reversible',
        );
        if (ex.code != 'network_error') map.reset('tx-1');
        final k2 = map.getOrCreateKey('tx-1', 'Wrong amount');
        expect(k2, isNot(equals(k1)));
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

      test('same input after network_error -> same key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp());
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp());
        expect(k2, equals(k1));
      });

      test('changed period -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp(periodId: '2026-11'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(periodId: '2026-12'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed method -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp(method: 'esewa'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(method: 'khalti'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed reference -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp(reference: 'REF-1111'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(reference: 'REF-2222'));
        expect(k2, isNot(equals(k1)));
      });

      test('changed note -> new key', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp(note: 'Note 1'));
        slot.onNetworkError();
        final k2 = slot.getOrCreateKey(fp(note: 'Note 2'));
        expect(k2, isNot(equals(k1)));
      });

      test('success -> discarded', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp());
        slot.reset();
        final k2 = slot.getOrCreateKey(fp());
        expect(k2, isNot(equals(k1)));
      });

      test('non-network error -> discarded', () {
        var counter = 0;
        final slot = IdempotencySlot(keyGenerator: () => 'sub-${++counter}');

        final k1 = slot.getOrCreateKey(fp());
        const ex = ApiException(code: 'period_not_open', message: 'Not open');
        if (ex.code != 'network_error') slot.reset();
        final k2 = slot.getOrCreateKey(fp());
        expect(k2, isNot(equals(k1)));
      });
    });

    // ── Write 4: rejectPayment (reason, note) ─────────────────────────────────
    group('rejectPayment', () {
      test('same reason/note after network_error -> same key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        map.onNetworkError('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'wrongAmount|Short by 50');
        expect(k2, equals(k1));
      });

      test('changed rejection reason -> new key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Check slip');
        map.onNetworkError('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'referenceNotFound|Check slip');
        expect(k2, isNot(equals(k1)));
      });

      test('changed rejection note -> new key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Note A');
        map.onNetworkError('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'wrongAmount|Note B');
        expect(k2, isNot(equals(k1)));
      });

      test('success -> discarded', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short');
        map.reset('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'wrongAmount|Short');
        expect(k2, isNot(equals(k1)));
      });

      test('non-network error -> discarded', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'rej-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'wrongAmount|Short');
        const ex = ApiException(
          code: 'already_reviewed',
          message: 'Already reviewed',
        );
        if (ex.code != 'network_error') map.reset('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'wrongAmount|Short');
        expect(k2, isNot(equals(k1)));
      });
    });

    // ── Write 5: verifyPayment (submissionId) ─────────────────────────────────
    group('verifyPayment', () {
      test('same submission after network_error -> same key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onNetworkError('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'sub-1');
        expect(k2, equals(k1));
      });

      test('different submission -> different key', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.onNetworkError('sub-1');
        final k2 = map.getOrCreateKey('sub-2', 'sub-2');
        expect(k2, isNot(equals(k1)));
      });

      test('success -> discarded', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        map.reset('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'sub-1');
        expect(k2, isNot(equals(k1)));
      });

      test('non-network error -> discarded', () {
        var counter = 0;
        final map = IdempotencySlotMap(keyGenerator: () => 'ver-${++counter}');

        final k1 = map.getOrCreateKey('sub-1', 'sub-1');
        const ex = ApiException(
          code: 'cannot_review_own_payment',
          message: 'Cannot review',
        );
        if (ex.code != 'network_error') map.reset('sub-1');
        final k2 = map.getOrCreateKey('sub-1', 'sub-1');
        expect(k2, isNot(equals(k1)));
      });
    });
  });
}
