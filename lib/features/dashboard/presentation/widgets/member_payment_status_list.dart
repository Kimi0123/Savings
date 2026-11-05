import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_status_chip.dart';
import '../../domain/entities/dashboard_summary.dart';

/// Card list presenting each group member's payment status for the active period.
class MemberPaymentStatusList extends StatelessWidget {
  /// Member contribution statuses to display.
  final List<MemberPaymentStatus> members;

  /// Creates a const [MemberPaymentStatusList].
  const MemberPaymentStatusList({super.key, required this.members});

  static String _getInitials(String name) {
    final clean = name.replaceAll(RegExp(r'\(.*?\)'), '').trim();
    final parts = clean
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Payment status', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s12),
        Card(
          child: Column(
            children: [
              for (int i = 0; i < members.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTapTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s16,
                      vertical: AppSpacing.s8,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: theme.colorScheme.primary.withValues(
                            alpha: AppColors.avatarTintAlpha,
                          ),
                          child: Text(
                            _getInitials(members[i].displayName),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.brandText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Text(
                            members[i].displayName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        AppStatusChip(status: members[i].status),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
