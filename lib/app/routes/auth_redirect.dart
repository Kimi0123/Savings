/// Pure function resolving declarative authentication redirect rules for GoRouter.
library;

import '../../features/authentication/domain/entities/auth_state.dart';
import 'route_names.dart';

/// Evaluates the current [auth] state and navigation [location] to determine
/// if an authentication redirection is required.
///
/// Returns the redirect route path if redirection is needed, or null to allow
/// the navigation to proceed.
String? resolveAuthRedirect({
  required AuthState auth,
  required String location,
}) {
  final path = Uri.tryParse(location)?.path ?? location;

  return switch (auth) {
    AuthInitializing() =>
      path == RouteNames.splashPath ? null : RouteNames.splashPath,
    Unauthenticated() => switch (path) {
      RouteNames.welcomePath ||
      RouteNames.loginPath ||
      RouteNames.registerPath ||
      RouteNames.forgotPasswordPath ||
      RouteNames.verifyEmailPath => null,
      _ => RouteNames.welcomePath,
    },
    Authenticated(:final user) =>
      user.hasGroup
          ? (path == RouteNames.splashPath ||
                    path == RouteNames.welcomePath ||
                    path == RouteNames.loginPath ||
                    path == RouteNames.registerPath ||
                    path == RouteNames.forgotPasswordPath ||
                    path == RouteNames.verifyEmailPath ||
                    path.startsWith(RouteNames.groupSetupPath)
                ? RouteNames.homePath
                : null)
          : (path.startsWith(RouteNames.groupSetupPath)
                ? null
                : RouteNames.groupSetupPath),
  };
}
