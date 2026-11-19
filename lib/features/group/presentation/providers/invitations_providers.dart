import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_config.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/mock_group_store_provider.dart';
import '../../../../core/providers/retry_policy.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../authentication/domain/entities/auth_state.dart';
import '../../data/repositories/api_invitations_repository.dart';
import '../../data/repositories/mock_invitations_repository.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/repositories/invitations_repository.dart';

/// Direct provider for the API-backed [InvitationsRepository].
final apiInvitationsRepositoryProvider = Provider<InvitationsRepository>((ref) {
  return ApiInvitationsRepository(client: ref.watch(apiClientProvider));
});

final invitationsRepositoryProvider = Provider<InvitationsRepository>((ref) {
  final apiEnabled = ref.watch(apiEnabledProvider);
  if (apiEnabled) {
    return ref.watch(apiInvitationsRepositoryProvider);
  }
  return MockInvitationsRepository(
    store: ref.watch(mockGroupStoreProvider),
    currentUser: () => switch (ref.read(authControllerProvider)) {
      Authenticated(:final user) => user,
      _ => null,
    },
    now: ref.watch(clockProvider),
  );
});

final invitationsProvider = FutureProvider.autoDispose<List<Invitation>>((
  ref,
) async {
  final groupId = requireGroupId(ref);
  return ref
      .watch(invitationsRepositoryProvider)
      .getInvitations(groupId: groupId);
}, retry: noAutoRetry);

class JoinInvitationController extends Notifier<bool> {
  @override
  bool build() => false;
  Future<void> accept(String code, {String? idempotencyKey}) async {
    if (state) {
      return;
    }
    state = true;
    try {
      await ref
          .read(invitationsRepositoryProvider)
          .acceptInvitation(code: code, idempotencyKey: idempotencyKey);
      await ref.read(authControllerProvider.notifier).refreshUser();
    } finally {
      if (ref.mounted) {
        state = false;
      }
    }
  }
}

final joinInvitationControllerProvider =
    NotifierProvider<JoinInvitationController, bool>(
      JoinInvitationController.new,
    );

class InvitationActionsController extends Notifier<bool> {
  @override
  bool build() => false;
  Future<void> create({String? idempotencyKey}) async {
    if (state) return;
    state = true;
    try {
      await ref
          .read(invitationsRepositoryProvider)
          .createInvitation(
            groupId: requireGroupId(ref),
            idempotencyKey: idempotencyKey,
          );
      ref.invalidate(invitationsProvider);
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> revoke(String id) async {
    if (state) return;
    state = true;
    try {
      await ref
          .read(invitationsRepositoryProvider)
          .revokeInvitation(groupId: requireGroupId(ref), invitationId: id);
      ref.invalidate(invitationsProvider);
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final invitationActionsControllerProvider =
    NotifierProvider<InvitationActionsController, bool>(
      InvitationActionsController.new,
    );
