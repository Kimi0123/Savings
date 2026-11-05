import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/models/money.dart';

/// Card displaying the verified group balance and pending unverified submissions.
class BalanceCard extends StatelessWidget {
  /// The verified balance credited from approved ledger entries.
  final Money verifiedBalance;

  /// Sum of submitted payments pending verification (excluded from balance).
  final Money pendingAmount;

  /// Creates a const [BalanceCard].
  const BalanceCard({
    super.key,
    required this.verifiedBalance,
    required this.pendingAmount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);

    final semanticsLabel = pendingAmount.isZero
        ? 'Verified balance: ${verifiedBalance.formatted}. No pending payments.'
        : 'Verified balance: ${verifiedBalance.formatted}. Pending verification: ${pendingAmount.formatted}, not included in balance.';

    return Semantics(
      label: semanticsLabel,
      container: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Verified balance',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                verifiedBalance.formatted,
                style: AppTypography.amount(
                  color: theme.colorScheme.onSurface,
                  fontSize: 32,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                'Recorded in app · verified payments only',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              const Divider(),
              const SizedBox(height: AppSpacing.s12),
              if (pendingAmount.isZero)
                Row(
                  children: [
                    Icon(
                      LucideIcons.clock,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Text(
                      'No pending payments',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Icon(LucideIcons.clock, size: 16, color: semantic.warning),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pending verification: ${pendingAmount.formatted}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            'Not included in balance',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
