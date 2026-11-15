import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/money.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import 'group_providers.dart';

/// Creates a group and refreshes the authenticated session membership.
class CreateGroupController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Submits a single creation request while preventing duplicate submissions.
  Future<void> create({
    required String name,
    required Money contribution,
    required int dueDay,
    String? idempotencyKey,
  }) async {
    if (state) return;
    state = true;
    try {
      await ref
          .read(groupsRepositoryProvider)
          .createGroup(
            name: name,
            monthlyContribution: contribution,
            dueDay: dueDay,
            idempotencyKey: idempotencyKey,
          );
      await ref.read(authControllerProvider.notifier).refreshUser();
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

/// Tracks an in-flight create-group submission.
final createGroupControllerProvider =
    NotifierProvider<CreateGroupController, bool>(CreateGroupController.new);
