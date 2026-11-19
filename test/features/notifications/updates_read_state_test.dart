import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/api/api_exception.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/features/notifications/domain/repositories/updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';

import '../../helpers/test_app.dart';

class _FakeUpdatesRepo implements UpdatesRepository {
  List<UpdateItem> items = [];
  final List<String> markReadCalledIds = [];
  int markAllReadCalls = 0;
  Object? failWith;

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async => items;

  @override
  Future<void> markRead({
    required String groupId,
    required List<String> ids,
  }) async {
    markReadCalledIds.addAll(ids);
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> markAllRead({required String groupId}) async {
    markAllReadCalls++;
    if (failWith != null) throw failWith!;
  }
}

ProviderContainer _makeContainer(_FakeUpdatesRepo repo) {
  final container = ProviderContainer(
    overrides: [
      ...testAuthOverrides(
        fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
      ),
      updatesRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('Updates read state fire-and-forget and badge derivation', () {
    test(
      'markRead marks in-memory immediately and calls repo fire-and-forget',
      () async {
        final repo = _FakeUpdatesRepo();
        final item1 = UpdateItem(
          id: 'u-1',
          kind: UpdateKind.announcement,
          title: 'Title 1',
          body: 'Body 1',
          createdAt: DateTime(2026, 11, 10),
          isRead: false,
        );
        final item2 = UpdateItem(
          id: 'u-2',
          kind: UpdateKind.reminder,
          title: 'Title 2',
          body: 'Body 2',
          createdAt: DateTime(2026, 11, 9),
          isRead: false,
        );
        repo.items = [item1, item2];

        final container = _makeContainer(repo);

        // Initial unread count should be 2
        await container.read(updatesProvider.future);
        expect(container.read(unreadCountProvider), 2);

        // Call markRead
        container.read(readUpdateIdsProvider.notifier).markRead('u-1');

        // Unread count updates immediately in-memory to 1
        expect(container.read(unreadCountProvider), 1);
        expect(container.read(readUpdateIdsProvider).contains('u-1'), isTrue);

        // Verify repository was called
        expect(repo.markReadCalledIds, ['u-1']);
      },
    );

    test(
      'failing markRead never breaks the screen or the unread badge',
      () async {
        final repo = _FakeUpdatesRepo();
        repo.failWith = const ApiException(
          code: 'network_error',
          message: 'Network down',
        );
        final item = UpdateItem(
          id: 'u-1',
          kind: UpdateKind.announcement,
          title: 'Title 1',
          body: 'Body 1',
          createdAt: DateTime(2026, 11, 10),
          isRead: false,
        );
        repo.items = [item];

        final container = _makeContainer(repo);

        await container.read(updatesProvider.future);
        expect(container.read(unreadCountProvider), 1);

        // Should not throw
        expect(
          () => container.read(readUpdateIdsProvider.notifier).markRead('u-1'),
          returnsNormally,
        );

        // In-memory read state and unread count are preserved gracefully
        expect(container.read(readUpdateIdsProvider).contains('u-1'), isTrue);
        expect(container.read(unreadCountProvider), 0);
      },
    );

    test(
      'markAllRead calls repository and updates all items in memory',
      () async {
        final repo = _FakeUpdatesRepo();
        final item1 = UpdateItem(
          id: 'u-1',
          kind: UpdateKind.announcement,
          title: 'Title 1',
          body: 'Body 1',
          createdAt: DateTime(2026, 11, 10),
          isRead: false,
        );
        final item2 = UpdateItem(
          id: 'u-2',
          kind: UpdateKind.reminder,
          title: 'Title 2',
          body: 'Body 2',
          createdAt: DateTime(2026, 11, 9),
          isRead: false,
        );
        repo.items = [item1, item2];

        final container = _makeContainer(repo);
        await container.read(updatesProvider.future);
        expect(container.read(unreadCountProvider), 2);

        container.read(readUpdateIdsProvider.notifier).markAllRead([
          'u-1',
          'u-2',
        ]);

        expect(container.read(unreadCountProvider), 0);
        expect(repo.markAllReadCalls, 1);
      },
    );

    test('on next fetch the server isRead value wins', () async {
      final repo = _FakeUpdatesRepo();
      // Server returns u-1 as read, u-2 as unread
      repo.items = [
        UpdateItem(
          id: 'u-1',
          kind: UpdateKind.announcement,
          title: 'Title 1',
          body: 'Body 1',
          createdAt: DateTime(2026, 11, 10),
          isRead: true, // Server has it marked read
        ),
        UpdateItem(
          id: 'u-2',
          kind: UpdateKind.reminder,
          title: 'Title 2',
          body: 'Body 2',
          createdAt: DateTime(2026, 11, 9),
          isRead: false,
        ),
      ];

      final container = _makeContainer(repo);

      // Local readUpdateIdsProvider is empty at start
      expect(container.read(readUpdateIdsProvider), isEmpty);

      await container.read(updatesProvider.future);

      // Only u-2 is unread, because server isRead=true on u-1 wins!
      expect(container.read(unreadCountProvider), 1);
    });
  });
}
