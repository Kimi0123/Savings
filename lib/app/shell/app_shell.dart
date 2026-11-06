import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/notifications/presentation/providers/updates_providers.dart';

/// Displays the badge label: "9+" for counts above 9, or the count as text.
String _badgeLabel(int count) => count > 9 ? '9+' : '$count';

/// Application shell widget hosting persistent bottom navigation
/// and branch switching for the primary tab destinations.
class AppShell extends ConsumerWidget {
  /// The stateful navigation shell instance managed by GoRouter.
  final StatefulNavigationShell navigationShell;

  /// Creates a const [AppShell].
  const AppShell({super.key, required this.navigationShell});

  void _onDestinationSelected(BuildContext context, int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = GoRouter.of(context);
    final canPopNested = router.canPop();
    final unreadCount = ref.watch(unreadCountProvider);

    return PopScope(
      canPop: !canPopNested && navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (router.canPop()) {
          router.pop();
        } else if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (index) =>
              _onDestinationSelected(context, index),
          destinations: [
            const NavigationDestination(
              icon: Icon(LucideIcons.house),
              label: 'Home',
              tooltip: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(LucideIcons.users),
              label: 'Members',
              tooltip: 'Members',
            ),
            const NavigationDestination(
              icon: Icon(LucideIcons.activity),
              label: 'Activity',
              tooltip: 'Activity',
            ),
            NavigationDestination(
              icon: unreadCount > 0
                  ? Semantics(
                      label: 'Updates, $unreadCount unread',
                      excludeSemantics: true,
                      child: Badge(
                        label: Text(_badgeLabel(unreadCount)),
                        child: const Icon(LucideIcons.bell),
                      ),
                    )
                  : const Icon(LucideIcons.bell),
              label: 'Updates',
              tooltip: 'Updates',
            ),
            const NavigationDestination(
              icon: Icon(LucideIcons.user),
              label: 'Profile',
              tooltip: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
