import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/invitation_code.dart';
import '../providers/invitations_providers.dart';

class InvitationsScreen extends ConsumerStatefulWidget {
  const InvitationsScreen({super.key});

  @override
  ConsumerState<InvitationsScreen> createState() => _InvitationsScreenState();
}

class _InvitationsScreenState extends ConsumerState<InvitationsScreen> {
  String? _createInvitationKey;
  bool _lastFailedNetwork = false;

  Future<void> _handleCreateInvitation() async {
    if (!_lastFailedNetwork || _createInvitationKey == null) {
      _createInvitationKey = generateIdempotencyKey();
    }
    try {
      await ref
          .read(invitationActionsControllerProvider.notifier)
          .create(idempotencyKey: _createInvitationKey);
      _createInvitationKey = null;
      _lastFailedNetwork = false;
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        _lastFailedNetwork = true;
      } else {
        _createInvitationKey = null;
        _lastFailedNetwork = false;
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      _createInvitationKey = null;
      _lastFailedNetwork = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "We couldn't create an invitation. Please try again.",
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(invitationsProvider);
    final busy = ref.watch(invitationActionsControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Invitations')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(invitationsProvider),
        child: data.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ListView(
            children: [
              AppErrorState(
                message:
                    "We couldn't load invitations. Check your connection and try again.",
                onRetry: () => ref.invalidate(invitationsProvider),
              ),
            ],
          ),
          data: (invitations) => ListView(
            padding: AppSpacing.screenPadding,
            children: [
              FilledButton(
                onPressed: busy ? null : _handleCreateInvitation,
                child: const Text('Create invitation'),
              ),
              const SizedBox(height: AppSpacing.s16),
              if (invitations.isEmpty)
                const AppEmptyState(
                  icon: Icons.mail_outline,
                  title: 'No invitations yet',
                  message: 'Create an invitation to add a member.',
                ),
              for (final invitation in invitations)
                _InvitationCard(invitation: invitation),
            ],
          ),
        ),
      ),
    );
  }
}

class _InvitationCard extends ConsumerWidget {
  final Invitation invitation;
  const _InvitationCard({required this.invitation});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = invitation.status == InvitationStatus.pending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pending ? formatInvitationCode(invitation.code) : 'Code hidden',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(invitation.status.label),
            Text(
              'Created ${DateFormat('d MMM y').format(invitation.createdAt)}',
            ),
            Text(
              'Expires ${DateFormat('d MMM y').format(invitation.expiresAt)}',
            ),
            if (pending)
              Row(
                children: [
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: invitation.code),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Code copied')),
                        );
                      }
                    },
                    child: const Text('Copy code'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Revoke this invitation?'),
                          content: const Text(
                            'The code will stop working immediately.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Revoke'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref
                            .read(invitationActionsControllerProvider.notifier)
                            .revoke(invitation.id);
                      }
                    },
                    child: const Text('Revoke'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
