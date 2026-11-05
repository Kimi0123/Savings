import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Application shell widget hosting persistent bottom navigation
/// and branch switching for the primary tab destinations.
class AppShell extends StatelessWidget {
  /// The stateful navigation shell instance managed by GoRouter.
  final StatefulNavigationShell navigationShell;

  /// Creates a const [AppShell].
  const AppShell({super.key, required this.navigationShell});

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    final canPopNested = router.canPop();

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
          onDestinationSelected: _onDestinationSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(LucideIcons.house),
              label: 'Home',
              tooltip: 'Home',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.users),
              label: 'Members',
              tooltip: 'Members',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.activity),
              label: 'Activity',
              tooltip: 'Activity',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.bell),
              label: 'Updates',
              tooltip: 'Updates',
            ),
            NavigationDestination(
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
