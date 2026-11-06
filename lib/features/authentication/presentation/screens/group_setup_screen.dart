// TEMPORARY: Replaced by group create/join in the next feature task.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../providers/auth_providers.dart';

/// Temporary landing screen for authenticated users who have no group yet.
class GroupSetupScreen extends ConsumerWidget {
  /// Creates a const [GroupSetupScreen].
  const GroupSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Group Setup'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.authContentMaxWidth,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AppEmptyState(
                    icon: LucideIcons.users,
                    title: 'You are not in a group yet',
                    message:
                        'Creating or joining a group will be available soon.',
                  ),
                  const SizedBox(height: AppSpacing.s32),
                  OutlinedButton(
                    onPressed: () {
                      ref.read(authControllerProvider.notifier).signOut();
                    },
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
