/// Riverpod providers for the profile feature.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../../core/api/api_config.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../data/repositories/api_profile_repository.dart';
import '../../data/repositories/mock_profile_repository.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

/// Direct provider for the API-backed [ProfileRepository].
final apiProfileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ApiProfileRepository(client: ref.watch(apiClientProvider));
});

/// Provider exposing the active [ProfileRepository] instance.
///
/// Chooses the API-backed implementation when [apiEnabledProvider] is true;
/// otherwise falls back to the in-memory mock. The default build (no
/// `--dart-define=API_BASE_URL=...`) uses mocks exactly as before.
final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final apiEnabled = ref.watch(apiEnabledProvider);
  if (apiEnabled) {
    return ref.watch(apiProfileRepositoryProvider);
  }
  final userId = ref.watch(currentUserIdProvider);
  return MockProfileRepository(
    groups: ref.watch(mockGroupStoreProvider).groups,
    currentUserId: () => userId,
  );
});

/// Auto-disposing provider fetching the current user's profile.
final profileProvider = FutureProvider.autoDispose<UserProfile>((ref) async {
  final groupId = requireGroupId(ref);
  final repository = ref.watch(profileRepositoryProvider);
  return repository.getProfile(groupId: groupId);
}, retry: noAutoRetry);

/// Immutable state class holding per-session notification preferences.
class NotificationPreferences {
  /// Whether the user wants to receive announcement updates.
  final bool announcements;

  /// Whether the user wants to receive payment reminder updates.
  final bool paymentReminders;

  /// Whether the user wants to receive payment verification updates.
  final bool paymentVerification;

  /// Creates a [NotificationPreferences].
  const NotificationPreferences({
    this.announcements = true,
    this.paymentReminders = true,
    this.paymentVerification = true,
  });

  /// Creates a copy of these preferences with the given fields replaced.
  NotificationPreferences copyWith({
    bool? announcements,
    bool? paymentReminders,
    bool? paymentVerification,
  }) {
    return NotificationPreferences(
      announcements: announcements ?? this.announcements,
      paymentReminders: paymentReminders ?? this.paymentReminders,
      paymentVerification: paymentVerification ?? this.paymentVerification,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationPreferences &&
        other.announcements == announcements &&
        other.paymentReminders == paymentReminders &&
        other.paymentVerification == paymentVerification;
  }

  @override
  int get hashCode =>
      Object.hash(announcements, paymentReminders, paymentVerification);
}

/// In-memory notifier managing per-session notification preferences.
class NotificationPreferencesNotifier
    extends Notifier<NotificationPreferences> {
  @override
  NotificationPreferences build() {
    ref.watch(currentUserIdProvider);
    return const NotificationPreferences();
  }

  /// Sets whether announcements are enabled.
  void setAnnouncements(bool value) {
    state = state.copyWith(announcements: value);
  }

  /// Sets whether payment reminders are enabled.
  void setPaymentReminders(bool value) {
    state = state.copyWith(paymentReminders: value);
  }

  /// Sets whether payment verification notifications are enabled.
  void setPaymentVerification(bool value) {
    state = state.copyWith(paymentVerification: value);
  }
}

/// Provider holding per-session notification preferences (not persisted).
final notificationPreferencesProvider =
    NotifierProvider<NotificationPreferencesNotifier, NotificationPreferences>(
      NotificationPreferencesNotifier.new,
    );
