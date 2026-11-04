import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../foundation_preview_screen.dart';
import 'route_names.dart';

/// Riverpod provider exposing the application [GoRouter].
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: RouteNames.homePath,
    routes: [
      GoRoute(
        name: RouteNames.home,
        path: RouteNames.homePath,
        builder: (context, state) => const FoundationPreviewScreen(),
      ),
    ],
  );
});
