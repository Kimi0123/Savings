import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/notifications/data/repositories/mock_updates_repository.dart';
import 'package:broke_travelers/features/notifications/domain/entities/update_item.dart';
import 'package:broke_travelers/features/notifications/domain/repositories/updates_repository.dart';
import 'package:broke_travelers/features/notifications/presentation/providers/updates_providers.dart';

import '../../helpers/test_app.dart';

void main() {
  group('ReadUpdateIdsNotifier', () {
    ProviderContainer makeContainer() {
      return ProviderContainer(
        overrides: [
          ...testAuthOverrides(
            fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
          ),
          updatesRepositoryProvider.overrideWithValue(
            MockUpdatesRepository(
              latency: Duration.zero,
              updates: [
                UpdateItem(
                  id: 'u1',
                  kind: UpdateKind.paymentVerification,
                  title: 'Payment 1',
                  body: 'Body 1',
                  createdAt: DateTime(2026, 11, 4),
                  isRead: false,
                ),
                UpdateItem(
                  id: 'u2',
                  kind: UpdateKind.reminder,
                  title: 'Reminder 2',
                  body: 'Body 2',
                  createdAt: DateTime(2026, 11, 2),
                  isRead: false,
                ),
              ],
            ),
          ),
        ],
      );
    }

    test('markRead decreases unreadCount by 1', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      // Load updates first.
      await container.read(updatesProvider.future);
      expect(container.read(unreadCountProvider), equals(2));

      container.read(readUpdateIdsProvider.notifier).markRead('u1');
      expect(container.read(unreadCountProvider), equals(1));
    });

    test('markAllRead reduces count to 0', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(updatesProvider.future);
      expect(container.read(unreadCountProvider), equals(2));

      container.read(readUpdateIdsProvider.notifier).markAllRead(['u1', 'u2']);
      expect(container.read(unreadCountProvider), equals(0));
    });

    test('markAllRead is idempotent', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(updatesProvider.future);
      container.read(readUpdateIdsProvider.notifier).markAllRead(['u1', 'u2']);
      container.read(readUpdateIdsProvider.notifier).markAllRead(['u1', 'u2']);
      expect(container.read(unreadCountProvider), equals(0));
    });

    test('markRead on unknown id does not crash', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(updatesProvider.future);
      expect(
        () => container
            .read(readUpdateIdsProvider.notifier)
            .markRead('nonexistent-id'),
        returnsNormally,
      );
      // Count unchanged (nonexistent ids do not affect known items).
      expect(container.read(unreadCountProvider), equals(2));
    });

    test('unreadCountProvider returns 0 while loading', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      // Don't await — provider is in loading state.
      expect(container.read(unreadCountProvider), equals(0));
    });

    test('readUpdateIds state persists across provider invalidations', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(updatesProvider.future);
      container.read(readUpdateIdsProvider.notifier).markRead('u1');
      expect(container.read(unreadCountProvider), equals(1));

      // Invalidate the autoDispose updatesProvider (simulates pull-to-refresh).
      container.refresh(updatesProvider);
      await container.read(updatesProvider.future);

      // Read IDs must survive the refresh — still 1 unread.
      expect(container.read(unreadCountProvider), equals(1));
    });
  });

  group('unreadCountProvider', () {
    test('respects seeded isRead=true as already-read initial state', () async {
      final allReadRepo = MockUpdatesRepository(
        latency: Duration.zero,
        updates: [
          UpdateItem(
            id: 'x1',
            kind: UpdateKind.announcement,
            title: 'Read item',
            body: 'body',
            createdAt: DateTime(2026, 1, 1),
            isRead: true,
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          ...testAuthOverrides(
            fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
          ),
          updatesRepositoryProvider.overrideWithValue(allReadRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(updatesProvider.future);
      expect(container.read(unreadCountProvider), equals(0));
    });

    test('readId set overrides seeded isRead=false', () async {
      final container = ProviderContainer(
        overrides: [
          ...testAuthOverrides(
            fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
          ),
          updatesRepositoryProvider.overrideWithValue(
            MockUpdatesRepository(
              latency: Duration.zero,
              updates: [
                UpdateItem(
                  id: 'u1',
                  kind: UpdateKind.paymentVerification,
                  title: 'Payment 1',
                  body: 'Body 1',
                  createdAt: DateTime(2026, 11, 4),
                  isRead: false,
                ),
                UpdateItem(
                  id: 'u2',
                  kind: UpdateKind.reminder,
                  title: 'Reminder 2',
                  body: 'Body 2',
                  createdAt: DateTime(2026, 11, 2),
                  isRead: false,
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(updatesProvider.future);
      // Both u1 and u2 start unread.
      expect(container.read(unreadCountProvider), equals(2));

      // The read-ID set overrides seeded isRead.
      container.read(readUpdateIdsProvider.notifier).markRead('u1');
      container.read(readUpdateIdsProvider.notifier).markRead('u2');
      expect(container.read(unreadCountProvider), equals(0));
    });

    test(
      'unreadCountProvider does not flicker to 0 during refresh/reload',
      () async {
        final container = ProviderContainer(
          overrides: [
            ...testAuthOverrides(
              fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
            ),
            updatesRepositoryProvider.overrideWithValue(
              MockUpdatesRepository(
                latency: const Duration(milliseconds: 50),
                updates: [
                  UpdateItem(
                    id: 'u1',
                    kind: UpdateKind.paymentVerification,
                    title: 'Payment 1',
                    body: 'Body 1',
                    createdAt: DateTime(2026, 11, 4),
                    isRead: false,
                  ),
                  UpdateItem(
                    id: 'u2',
                    kind: UpdateKind.reminder,
                    title: 'Reminder 2',
                    body: 'Body 2',
                    createdAt: DateTime(2026, 11, 2),
                    isRead: false,
                  ),
                ],
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(unreadCountProvider, (_, _) {});
        addTearDown(sub.close);

        await container.read(updatesProvider.future);
        expect(container.read(unreadCountProvider), equals(2));

        final reloadValues = <int>[];
        final reloadSub = container.listen(
          unreadCountProvider,
          (previous, next) => reloadValues.add(next),
        );
        addTearDown(reloadSub.close);

        // Trigger refresh (invalidation)
        container.invalidate(updatesProvider);

        // While refreshing and waiting for reload:
        final countWhileReloading = container.read(unreadCountProvider);
        expect(countWhileReloading, equals(2));

        await container.read(updatesProvider.future);
        expect(container.read(unreadCountProvider), equals(2));

        // Assert it never dropped to 0 during reload
        expect(reloadValues, isNot(contains(0)));
      },
    );

    test('unreadCountProvider returns 0 on repository error', () async {
      final container = ProviderContainer(
        overrides: [
          ...testAuthOverrides(
            fixedState: const AuthState.authenticated(kDefaultTestAuthUser),
          ),
          updatesRepositoryProvider.overrideWithValue(
            const _ThrowingUpdatesRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      try {
        await container.read(updatesProvider.future);
      } catch (_) {
        // Expected error
      }

      expect(container.read(unreadCountProvider), equals(0));
    });
  });
}

class _ThrowingUpdatesRepository implements UpdatesRepository {
  const _ThrowingUpdatesRepository();

  @override
  Future<List<UpdateItem>> getUpdates({required String groupId}) async {
    throw Exception('Failed to load updates');
  }

  @override
  Future<void> markRead({
    required String groupId,
    required List<String> ids,
  }) async {}

  @override
  Future<void> markAllRead({required String groupId}) async {}
}
