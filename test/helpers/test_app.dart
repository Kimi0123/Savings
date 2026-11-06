import 'package:flutter_riverpod/src/internals.dart' show Override;

import 'package:broke_travelers/core/mock/mock_auth_data.dart';
import 'package:broke_travelers/features/authentication/data/repositories/mock_auth_repository.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_state.dart';
import 'package:broke_travelers/features/authentication/domain/entities/auth_user.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';

/// Default authenticated test user associated with group "g1".
const kDefaultTestAuthUser = AuthUser(
  id: MockAuthData.demoUserId,
  name: MockAuthData.demoUserName,
  email: MockAuthData.demoUserEmail,
  groupId: MockAuthData.demoUserGroupId,
);

/// Test user with no group association.
const kTestUserNoGroup = AuthUser(
  id: 'u-no-group',
  name: 'New User',
  email: 'newuser@example.com',
  groupId: null,
);

class _FixedAuthController extends AuthController {
  final AuthState fixedState;
  _FixedAuthController(this.fixedState);

  @override
  AuthState build() => fixedState;
}

/// Creates ProviderScope overrides that pre-authenticate [restoredUser] with zero latency
/// or inject [fixedState] directly into [authControllerProvider].
List<Override> testAuthOverrides({
  AuthUser? restoredUser = kDefaultTestAuthUser,
  AuthState? fixedState,
}) {
  if (fixedState != null) {
    return [
      authControllerProvider.overrideWith(
        () => _FixedAuthController(fixedState),
      ),
    ];
  }
  return [
    authRepositoryProvider.overrideWithValue(
      MockAuthRepository(latency: Duration.zero, restoredUser: restoredUser),
    ),
  ];
}
