import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../domain/entities/approval_request.dart';
import '../providers/approvals_providers.dart';
import '../widgets/approval_status_chip.dart';

enum ApprovalListFilter { all, open, decided, executed }

final approvalListFilterProvider =
    NotifierProvider<ApprovalListFilterNotifier, ApprovalListFilter>(
      ApprovalListFilterNotifier.new,
    );

class ApprovalListFilterNotifier extends Notifier<ApprovalListFilter> {
  @override
  ApprovalListFilter build() => ApprovalListFilter.all;

  void setFilter(ApprovalListFilter value) => state = value;
}

class ApprovalsScreen extends ConsumerWidget {
  const ApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final approvals = ref.watch(approvalsProvider);
    final filter = ref.watch(approvalListFilterProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Approvals')),
      body: approvals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: AppErrorState(
            message:
                "We couldn't load approvals. Check your connection and try again.",
            onRetry: () => ref.invalidate(approvalsProvider),
          ),
        ),
        data: (items) {
          final visible = items
              .where(
                (item) => switch (filter) {
                  ApprovalListFilter.all => true,
                  ApprovalListFilter.open => item.status == ApprovalStatus.open,
                  ApprovalListFilter.decided => {
                    ApprovalStatus.approved,
                    ApprovalStatus.rejected,
                    ApprovalStatus.cancelled,
                    ApprovalStatus.expired,
                  }.contains(item.status),
                  ApprovalListFilter.executed =>
                    item.status == ApprovalStatus.executed,
                },
              )
              .toList();
          return Column(
            children: [
              Padding(
                padding: AppSpacing.screenPadding,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: () => context.push(RouteNames.newApprovalPath),
                    child: const Text('New request'),
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
                child: Row(
                  children: [
                    for (final option in ApprovalListFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.s8),
                        child: FilterChip(
                          label: Text(
                            option.name[0].toUpperCase() +
                                option.name.substring(1),
                          ),
                          selected: filter == option,
                          onSelected: (_) => ref
                              .read(approvalListFilterProvider.notifier)
                              .setFilter(option),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? const AppEmptyState(
                        icon: Icons.how_to_vote_outlined,
                        title: 'No requests yet',
                        message:
                            'Requests for group spending will appear here.',
                      )
                    : ListView.builder(
                        padding: AppSpacing.screenPadding,
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final item = visible[index];
                          return _ApprovalCard(item: item);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  final ApprovalRequest item;

  const _ApprovalCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final requester = item.isMine
        ? '${item.requesterName} (you)'
        : item.requesterName;
    return Semantics(
      button: true,
      label: '${item.title}, ${item.status.label}',
      child: Card(
        margin: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: InkWell(
          onTap: () => context.push(RouteNames.approvalDetailPath(item.id)),
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    ApprovalStatusChip(status: item.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                Text('${item.kind.label} · $requester'),
                Text('${item.amount.formatted} · ${item.payee}'),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  '${item.approveCount} of ${item.votesNeeded} approvals needed',
                ),
                if (item.canVote)
                  const Text(
                    'Your vote is needed',
                    semanticsLabel: 'Your vote is needed',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
