import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/dashboard/presentation/screens/home_screen.dart';
import '../../features/members/presentation/screens/member_detail_screen.dart';
import '../../features/members/presentation/screens/members_screen.dart';
import '../../features/notifications/presentation/screens/updates_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/transactions/presentation/screens/activity_screen.dart';
import '../../features/transactions/presentation/screens/transaction_detail_screen.dart';
import '../shell/app_shell.dart';
import 'route_names.dart';

/// Factory function creating the application [GoRouter].
GoRouter createRouter({String initialLocation = RouteNames.homePath}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.home,
                path: RouteNames.homePath,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.members,
                path: RouteNames.membersPath,
                builder: (context, state) => const MembersScreen(),
                routes: [
                  GoRoute(
                    name: RouteNames.memberDetail,
                    path: ':memberId',
                    builder: (context, state) {
                      final memberId = state.pathParameters['memberId'] ?? '';
                      return MemberDetailScreen(memberId: memberId);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.activity,
                path: RouteNames.activityPath,
                builder: (context, state) => const ActivityScreen(),
                routes: [
                  GoRoute(
                    name: RouteNames.activityDetail,
                    path: ':transactionId',
                    builder: (context, state) {
                      final transactionId =
                          state.pathParameters['transactionId'] ?? '';
                      return TransactionDetailScreen(
                        transactionId: transactionId,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.updates,
                path: RouteNames.updatesPath,
                builder: (context, state) => const UpdatesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.profile,
                path: RouteNames.profilePath,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Riverpod provider exposing the application [GoRouter].
final routerProvider = Provider<GoRouter>((ref) {
  return createRouter();
});
