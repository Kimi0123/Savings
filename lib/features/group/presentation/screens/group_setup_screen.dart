import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_mark.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';

/// Landing screen for an authenticated user without a group.
class GroupSetupScreen extends ConsumerWidget {
  const GroupSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Set up your group'),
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
              children: [
                const AppMark(),
                const SizedBox(height: AppSpacing.s24),
                Text(
                  'Set up your group',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.s12),
                const Text(
                  'Create a group to start tracking your savings together.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.s24),
                FilledButton(
                  onPressed: () => context.push(RouteNames.createGroupPath),
                  child: const Text('Create a group'),
                ),
                const SizedBox(height: AppSpacing.s12),
                const Text(
                  'Have an invitation? Joining with a code is coming soon.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.s32),
                OutlinedButton(
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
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
