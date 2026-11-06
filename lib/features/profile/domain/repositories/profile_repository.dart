/// Repository contract for fetching the current user's profile.
library;

import '../entities/user_profile.dart';

/// Contract for retrieving the logged-in user's profile from any data source.
abstract interface class ProfileRepository {
  /// Returns the current user's [UserProfile].
  Future<UserProfile> getProfile({required String groupId});
}
