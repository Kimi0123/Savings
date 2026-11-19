import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/approval_exception.dart';
import '../../domain/entities/approval_request.dart';
import '../providers/approvals_providers.dart';
import '../widgets/approval_status_chip.dart';

class ApprovalDetailScreen extends ConsumerWidget {
  final String requestId;

  const ApprovalDetailScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(approvalProvider(requestId));
    return Scaffold(
      appBar: AppBar(title: const Text('Request')),
      body: request.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: AppErrorState(
            message:
                "We couldn't load this request. Check your connection and try again.",
            onRetry: () => ref.invalidate(approvalProvider(requestId)),
          ),
        ),
        data: (item) => item == null
            ? const AppEmptyState(
                icon: Icons.search_off,
                title: 'Request not found',
                message: 'This request is no longer available.',
              )
            : _ApprovalDetailBody(request: item),
      ),
    );
  }
}

class _ApprovalDetailBody extends ConsumerWidget {
  final ApprovalRequest request;

  const _ApprovalDetailBody({required this.request});

  String _failure(Object error) {
    if (error is ApprovalException) {
      return switch (error.code) {
        ApprovalErrorCode.alreadyVoted =>
          'You have already voted on this request.',
        ApprovalErrorCode.notOpen => 'This request is no longer open.',
        ApprovalErrorCode.notEligible => "You can't vote on this request.",
        ApprovalErrorCode.ownRequest => "You can't act on your own request.",
        ApprovalErrorCode.notApproved => 'This request has not been approved.',
        ApprovalErrorCode.alreadyExecuted =>
          'This payment was already recorded.',
        ApprovalErrorCode.insufficientBalance =>
          "The group's verified balance is too low to record this payment.",
        _ => 'We couldn’t update the request. Please try again.',
      };
    }
    if (error is ApiException) {
      if (error.code == 'idempotency_conflict') {
        return error.message;
      }
      return 'We couldn’t update the request. Please try again.';
    }
    if (error is PermissionDeniedException || error is GroupAccessException) {
      return "You can't do that for this group.";
    }
    return "You can't do that for this group.";
  }

  Future<void> _vote(
    BuildContext context,
    WidgetRef ref,
    ApprovalVoteChoice choice,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          choice == ApprovalVoteChoice.approve
              ? 'Approve this request?'
              : 'Reject this request?',
        ),
        content: const Text("Your vote can't be changed."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(voteApprovalControllerProvider.notifier)
          .vote(requestId: request.id, choice: choice);
    } catch (error) {
      if (context.mounted) _showError(context, _failure(error));
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this request?'),
        content: const Text('This request will no longer collect votes.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(cancelApprovalControllerProvider.notifier)
          .cancel(request.id);
    } catch (error) {
      if (context.mounted) _showError(context, _failure(error));
    }
  }

  Future<void> _execute(BuildContext context, WidgetRef ref) async {
    PaymentMethod? method;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Record payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Have you paid ${request.payee} ${request.amount.formatted} outside the app? Confirming adds a withdrawal/expense to the group’s verified records.',
              ),
              DropdownButtonFormField<PaymentMethod>(
                decoration: const InputDecoration(labelText: 'Payment method'),
                items: [
                  for (final item in PaymentMethod.values)
                    DropdownMenuItem(value: item, child: Text(item.label)),
                ],
                onChanged: (value) => setState(() => method = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final result = await ref
          .read(executeApprovalControllerProvider.notifier)
          .execute(requestId: request.id, method: method);
      if (result?.executedTransactionId != null && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Payment recorded')));
      }
    } catch (error) {
      if (context.mounted) _showError(context, _failure(error));
    }
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final treasurer = profile?.roles.contains(GroupRole.treasurer) ?? false;
    final waiting = request.status == ApprovalStatus.open
        ? request.votes.map((vote) => vote.memberId).toSet().length
        : 0;
    return ListView(
      padding: AppSpacing.screenPadding,
      children: [
        Card(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text('${request.kind.label} · ${request.requesterName}'),
                Text(request.payee),
                Text(request.amount.formatted),
                Text('Created ${_date(request.createdAt)}'),
                if (request.status == ApprovalStatus.open)
                  Text('Expires ${_date(request.expiresAt)}'),
                if (request.description?.isNotEmpty == true)
                  Text(request.description!),
                ApprovalStatusChip(status: request.status),
                Text(
                  '${request.approveCount} approved, ${request.rejectCount} rejected, ${request.votesNeeded} needed of ${request.eligibleCount} eligible',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        if (request.votes.isNotEmpty) ...[
          Text('Votes', style: Theme.of(context).textTheme.titleMedium),
          for (final vote in request.votes)
            ListTile(
              leading: Icon(
                vote.choice == ApprovalVoteChoice.approve
                    ? Icons.check_circle_outline
                    : Icons.cancel_outlined,
              ),
              title: Text(vote.memberName),
              subtitle: Text(
                '${vote.choice == ApprovalVoteChoice.approve ? 'Approved' : 'Rejected'} · ${_date(vote.at)}',
              ),
            ),
        ],
        if (waiting > request.votes.length &&
            request.status == ApprovalStatus.open)
          const Text('Waiting for more members to vote'),
        if (request.canVote) ...[
          FilledButton(
            onPressed: () => _vote(context, ref, ApprovalVoteChoice.approve),
            child: const Text('Approve'),
          ),
          OutlinedButton(
            onPressed: () => _vote(context, ref, ApprovalVoteChoice.reject),
            child: const Text('Reject'),
          ),
        ],
        if (request.isMine && request.status == ApprovalStatus.open)
          OutlinedButton(
            onPressed: () => _cancel(context, ref),
            child: const Text('Cancel request'),
          ),
        if (treasurer && request.status == ApprovalStatus.approved)
          FilledButton(
            onPressed: () => _execute(context, ref),
            child: const Text('Record payment'),
          ),
        if (request.status == ApprovalStatus.approved && !treasurer)
          const Text('Waiting for a treasurer to record the payment.'),
        if (request.status == ApprovalStatus.rejected)
          const Text('This request was not approved.'),
        if (request.executedTransactionId != null)
          ListTile(
            title: Text('Transaction: ${request.title}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(
              RouteNames.activityDetailPath(request.executedTransactionId!),
            ),
          ),
      ],
    );
  }
}

String _date(DateTime date) => '${date.day} ${_month(date.month)} ${date.year}';

String _month(int month) => const [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
][month - 1];
