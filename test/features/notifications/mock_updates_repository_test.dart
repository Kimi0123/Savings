import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/shared/enums/payment_status.dart';
import 'package:broke_travelers/shared/models/money.dart';
import 'package:broke_travelers/shared/utils/day_ordinal.dart';

void main() {
  group('MockUpdatesRepository', () {
    final repo = MockUpdatesRepository(latency: Duration.zero);

    test('returns exactly 5 items', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      expect(items, hasLength(5));
    });

    test('items are sorted newest first by createdAt', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      for (int i = 0; i < items.length - 1; i++) {
        expect(
          items[i].createdAt.isAfter(items[i + 1].createdAt) ||
              items[i].createdAt.isAtSameMomentAs(items[i + 1].createdAt),
          isTrue,
          reason:
              'Item $i (${items[i].id}) should be >= item ${i + 1} (${items[i + 1].id})',
        );
      }
    });

    test('first item is u1 (most recent, 2026-11-04)', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      expect(items.first.id, equals('u1'));
      expect(items.first.createdAt, equals(DateTime(2026, 11, 4)));
    });

    test('last item is u5 (oldest, 2026-09-01)', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      expect(items.last.id, equals('u5'));
      expect(items.last.createdAt, equals(DateTime(2026, 9, 1)));
    });

    test('default unread count is 2 (u1 and u2)', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      final unreadCount = items.where((item) => !item.isRead).length;
      expect(unreadCount, equals(2));
    });

    test('u1 and u2 are unread, u3/u4/u5 are read', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      final byId = {for (final item in items) item.id: item};
      expect(byId['u1']!.isRead, isFalse);
      expect(byId['u2']!.isRead, isFalse);
      expect(byId['u3']!.isRead, isTrue);
      expect(byId['u4']!.isRead, isTrue);
      expect(byId['u5']!.isRead, isTrue);
    });

    test(
      'u1 is paymentVerification kind mentioning pending member name and derived month',
      () async {
        final items = await repo.getUpdates(groupId: 'g1');
        final u1 = items.firstWhere((e) => e.id == 'u1');
        expect(u1.kind, equals(UpdateKind.paymentVerification));

        // Derivation cross-check:
        final pendingEntry = kMockDefaultEntries.firstWhere(
          (e) => e.status == PaymentStatus.pendingVerification,
        );
        final pendingMember = kMockRoster.firstWhere(
          (m) => m.id == pendingEntry.memberId,
        );
        final derivedMonth = DateFormat('MMMM').format(pendingEntry.occurredAt);

        // Assert derived strings match expected literals
        expect(pendingMember.name, equals('Hari'));
        expect(derivedMonth, equals('November'));

        // Assert u1 body equals derived expectation and contains the literals
        expect(
          u1.body,
          equals(
            "${pendingMember.name}'s $derivedMonth contribution is pending. It is not "
            'included in the verified balance.',
          ),
        );
        expect(u1.body, contains('Hari'));
        expect(u1.body, contains('November'));
      },
    );

    test(
      'u2 derives title and body from kMockDueDate via DateFormat',
      () async {
        final items = await repo.getUpdates(groupId: 'g1');
        final u2 = items.firstWhere((e) => e.id == 'u2');
        expect(u2.kind, equals(UpdateKind.reminder));

        // Derivation cross-check from shared constant kMockDueDate:
        final expectedDayMonth = DateFormat('d MMM').format(kMockDueDate);
        final expectedMonthLong = DateFormat('MMMM').format(kMockDueDate);

        // Assert derived strings match expected literals once
        expect(expectedDayMonth, equals('5 Nov'));
        expect(expectedMonthLong, equals('November'));

        // Assert u2 title and body equal DateFormat-based expectations
        expect(u2.title, equals('Contributions due $expectedDayMonth'));
        expect(u2.title, equals('Contributions due 5 Nov'));

        expect(
          u2.body,
          equals(
            '$expectedMonthLong contributions are due on $expectedDayMonth.',
          ),
        );
        expect(u2.body, equals('November contributions are due on 5 Nov.'));
      },
    );

    test('u3 body derives from e10 (Group dinner, NPR 500)', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      final u3 = items.firstWhere((e) => e.id == 'u3');
      // Cross-check: derived amount from e10 must equal "NPR 500".
      final e10 = kMockDefaultEntries.firstWhere((e) => e.id == 'e10');
      final expectedAmount = Money.paisa(e10.magnitudePaisa).formatted;
      expect(expectedAmount, equals('NPR 500'));
      expect(u3.body, contains(expectedAmount));
    });

    test('u4 body derives from e09 (Bank interest, NPR 100)', () async {
      final items = await repo.getUpdates(groupId: 'g1');
      final u4 = items.firstWhere((e) => e.id == 'u4');
      // Cross-check: derived amount from e09 must equal "NPR 100".
      final e09 = kMockDefaultEntries.firstWhere((e) => e.id == 'e09');
      final expectedAmount = Money.paisa(e09.magnitudePaisa).formatted;
      expect(expectedAmount, equals('NPR 100'));
      expect(u4.body, contains(expectedAmount));
    });

    test(
      'u5 body derives from current user expectedPaisa (NPR 700) and formatDayOrdinal(dueDay)',
      () async {
        final items = await repo.getUpdates(groupId: 'g1');
        final u5 = items.firstWhere((e) => e.id == 'u5');

        // Cross-check: derived amount from current user roster must equal "NPR 700".
        final currentUser = kMockRoster.firstWhere((m) => m.userId == 'u-demo');
        final expectedAmount = Money.paisa(currentUser.expectedPaisa).formatted;
        final expectedOrdinal = formatDayOrdinal(kMockDueDate.day);

        expect(expectedAmount, equals('NPR 700'));
        expect(expectedOrdinal, equals('5th'));

        expect(
          u5.body,
          equals(
            'Monthly contribution is $expectedAmount, due on the $expectedOrdinal of each month.',
          ),
        );
        expect(u5.body, contains('5th'));
      },
    );

    test('injected custom list overrides defaults', () async {
      final custom = [
        UpdateItem(
          id: 'custom-1',
          kind: UpdateKind.announcement,
          title: 'Test',
          body: 'Body',
          createdAt: DateTime(2026, 1, 1),
          isRead: false,
        ),
      ];
      final customRepo = MockUpdatesRepository(
        latency: Duration.zero,
        updates: custom,
      );
      final items = await customRepo.getUpdates(groupId: 'g1');
      expect(items, hasLength(1));
      expect(items.first.id, equals('custom-1'));
    });

    test('injected list is sorted correctly', () async {
      final custom = [
        UpdateItem(
          id: 'b',
          kind: UpdateKind.reminder,
          title: 'B',
          body: 'Body B',
          createdAt: DateTime(2026, 1, 1),
          isRead: false,
        ),
        UpdateItem(
          id: 'a',
          kind: UpdateKind.announcement,
          title: 'A',
          body: 'Body A',
          createdAt: DateTime(2026, 6, 1),
          isRead: true,
        ),
      ];
      final customRepo = MockUpdatesRepository(
        latency: Duration.zero,
        updates: custom,
      );
      final items = await customRepo.getUpdates(groupId: 'g1');
      expect(items.first.id, equals('a')); // newer
      expect(items.last.id, equals('b')); // older
    });
  });
}
