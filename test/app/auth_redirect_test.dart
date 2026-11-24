import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/routes/auth_redirect.dart';
import 'package:broke_travelers/app/routes/route_names.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import '../helpers/test_app.dart';

void main() {
  group('resolveAuthRedirect table-driven tests', () {
    const locations = [
      RouteNames.splashPath,
      RouteNames.welcomePath,
      RouteNames.loginPath,
      RouteNames.registerPath,
      RouteNames.forgotPasswordPath,
      RouteNames.groupSetupPath,
      RouteNames.createGroupPath,
      RouteNames.joinGroupPath,
      RouteNames.homePath,
      '/members/m1',
      '/activity/e14',
      RouteNames.verifyEmailPath,
    ];

    group('AuthInitializing state', () {
      final expected = {
        RouteNames.splashPath: null,
        RouteNames.welcomePath: RouteNames.splashPath,
        RouteNames.loginPath: RouteNames.splashPath,
        RouteNames.registerPath: RouteNames.splashPath,
        RouteNames.forgotPasswordPath: RouteNames.splashPath,
        RouteNames.groupSetupPath: RouteNames.splashPath,
        RouteNames.createGroupPath: RouteNames.splashPath,
        RouteNames.joinGroupPath: RouteNames.splashPath,
        RouteNames.homePath: RouteNames.splashPath,
        '/members/m1': RouteNames.splashPath,
        '/activity/e14': RouteNames.splashPath,
        RouteNames.verifyEmailPath: RouteNames.splashPath,
      };

      for (final loc in locations) {
        test('at "$loc" redirects to ${expected[loc]}', () {
          final result = resolveAuthRedirect(
            auth: const AuthInitializing(),
            location: loc,
          );
          expect(result, equals(expected[loc]));
        });
      }
    });

    group('Unauthenticated state', () {
      final expected = {
        RouteNames.splashPath: RouteNames.welcomePath,
        RouteNames.welcomePath: null,
        RouteNames.loginPath: null,
        RouteNames.registerPath: null,
        RouteNames.forgotPasswordPath: null,
        RouteNames.groupSetupPath: RouteNames.welcomePath,
        RouteNames.createGroupPath: RouteNames.welcomePath,
        RouteNames.joinGroupPath: RouteNames.welcomePath,
        RouteNames.homePath: RouteNames.welcomePath,
        '/members/m1': RouteNames.welcomePath,
        '/activity/e14': RouteNames.welcomePath,
        RouteNames.verifyEmailPath: null,
      };

      for (final loc in locations) {
        test('at "$loc" redirects to ${expected[loc]}', () {
          final result = resolveAuthRedirect(
            auth: const Unauthenticated(),
            location: loc,
          );
          expect(result, equals(expected[loc]));
        });
      }
    });

    group('Authenticated without group state', () {
      final expected = {
        RouteNames.splashPath: RouteNames.groupSetupPath,
        RouteNames.welcomePath: RouteNames.groupSetupPath,
        RouteNames.loginPath: RouteNames.groupSetupPath,
        RouteNames.registerPath: RouteNames.groupSetupPath,
        RouteNames.forgotPasswordPath: RouteNames.groupSetupPath,
        RouteNames.groupSetupPath: null,
        RouteNames.createGroupPath: null,
        RouteNames.joinGroupPath: null,
        RouteNames.homePath: RouteNames.groupSetupPath,
        '/members/m1': RouteNames.groupSetupPath,
        '/activity/e14': RouteNames.groupSetupPath,
        RouteNames.verifyEmailPath: RouteNames.groupSetupPath,
      };

      for (final loc in locations) {
        test('at "$loc" redirects to ${expected[loc]}', () {
          final result = resolveAuthRedirect(
            auth: const Authenticated(kTestUserNoGroup),
            location: loc,
          );
          expect(result, equals(expected[loc]));
        });
      }
    });

    group('Authenticated with group state', () {
      final expected = {
        RouteNames.splashPath: RouteNames.homePath,
        RouteNames.welcomePath: RouteNames.homePath,
        RouteNames.loginPath: RouteNames.homePath,
        RouteNames.registerPath: RouteNames.homePath,
        RouteNames.forgotPasswordPath: RouteNames.homePath,
        RouteNames.groupSetupPath: RouteNames.homePath,
        RouteNames.createGroupPath: RouteNames.homePath,
        RouteNames.joinGroupPath: RouteNames.homePath,
        RouteNames.homePath: null,
        '/members/m1': null,
        '/activity/e14': null,
        RouteNames.verifyEmailPath: RouteNames.homePath,
      };

      for (final loc in locations) {
        test('at "$loc" redirects to ${expected[loc]}', () {
          final result = resolveAuthRedirect(
            auth: const Authenticated(kDefaultTestAuthUser),
            location: loc,
          );
          expect(result, equals(expected[loc]));
        });
      }
    });
  });
}
