import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_ledger_data.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/shared/models/money.dart';

void main() {
  group('MockUpdatesRepository', () {
    const repo = MockUpdatesRepository(latency: Duration.zero);

    test('returns exactly 5 items', () async {
      final items = await repo.getUpdates();
      expect(items, hasLength(5));
    });

    test('items are sorted newest first by createdAt', () async {
      final items = await repo.getUpdates();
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
      final items = await repo.getUpdates();
      expect(items.first.id, equals('u1'));
      expect(items.first.createdAt, equals(DateTime(2026, 11, 4)));
    });

    test('last item is u5 (oldest, 2026-09-01)', () async {
      final items = await repo.getUpdates();
      expect(items.last.id, equals('u5'));
      expect(items.last.createdAt, equals(DateTime(2026, 9, 1)));
    });

    test('default unread count is 2 (u1 and u2)', () async {
      final items = await repo.getUpdates();
      final unreadCount = items.where((item) => !item.isRead).length;
      expect(unreadCount, equals(2));
    });

    test('u1 and u2 are unread, u3/u4/u5 are read', () async {
      final items = await repo.getUpdates();
      final byId = {for (final item in items) item.id: item};
      expect(byId['u1']!.isRead, isFalse);
      expect(byId['u2']!.isRead, isFalse);
      expect(byId['u3']!.isRead, isTrue);
      expect(byId['u4']!.isRead, isTrue);
      expect(byId['u5']!.isRead, isTrue);
    });

    test(
      'u1 is paymentVerification kind mentioning pending member name',
      () async {
        final items = await repo.getUpdates();
        final u1 = items.firstWhere((e) => e.id == 'u1');
        expect(u1.kind, equals(UpdateKind.paymentVerification));
        // The pending member (Hari) name must appear in the body.
        expect(u1.body, contains('Hari'));
      },
    );

    test('u3 body derives from e10 (Group dinner, NPR 500)', () async {
      final items = await repo.getUpdates();
      final u3 = items.firstWhere((e) => e.id == 'u3');
      // Cross-check: derived amount from e10 must equal "NPR 500".
      final e10 = kMockDefaultEntries.firstWhere((e) => e.id == 'e10');
      final expectedAmount = Money.paisa(e10.magnitudePaisa).formatted;
      expect(expectedAmount, equals('NPR 500'));
      expect(u3.body, contains(expectedAmount));
    });

    test('u4 body derives from e09 (Bank interest, NPR 100)', () async {
      final items = await repo.getUpdates();
      final u4 = items.firstWhere((e) => e.id == 'u4');
      // Cross-check: derived amount from e09 must equal "NPR 100".
      final e09 = kMockDefaultEntries.firstWhere((e) => e.id == 'e09');
      final expectedAmount = Money.paisa(e09.magnitudePaisa).formatted;
      expect(expectedAmount, equals('NPR 100'));
      expect(u4.body, contains(expectedAmount));
    });

    test('u5 body derives from current user expectedPaisa (NPR 700)', () async {
      final items = await repo.getUpdates();
      final u5 = items.firstWhere((e) => e.id == 'u5');
      // Cross-check: derived amount from current user roster must equal "NPR 700".
      final currentUser = kMockRoster.firstWhere((m) => m.isCurrentUser);
      final expectedAmount = Money.paisa(currentUser.expectedPaisa).formatted;
      expect(expectedAmount, equals('NPR 700'));
      expect(u5.body, contains(expectedAmount));
    });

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
      final items = await customRepo.getUpdates();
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
      final items = await customRepo.getUpdates();
      expect(items.first.id, equals('a')); // newer
      expect(items.last.id, equals('b')); // older
    });
  });
}
