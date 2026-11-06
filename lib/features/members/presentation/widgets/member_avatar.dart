import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';

/// Predefined size tiers for [MemberAvatar].
enum MemberAvatarSize {
  /// Regular size for lists and cards (radius = [AppSpacing.memberAvatarRadiusRegular]).
  regular(AppSpacing.memberAvatarRadiusRegular),

  /// Large size for member detail profile header (radius = [AppSpacing.memberAvatarRadiusLarge]).
  large(AppSpacing.memberAvatarRadiusLarge);

  /// The radius in logical pixels for this avatar size.
  final double radius;

  const MemberAvatarSize(this.radius);
}

/// Circular avatar displaying a member''s initials on a brand-tinted background.
class MemberAvatar extends StatelessWidget {
  /// The member''s full or display name used to extract initials.
  final String name;

  /// The size tier of this avatar.
  final MemberAvatarSize size;

  /// Creates a const [MemberAvatar].
  const MemberAvatar({
    super.key,
    required this.name,
    this.size = MemberAvatarSize.regular,
  });

  /// Extracts up to two uppercase initials from [name], safely handling parentheticals
  /// and empty inputs.
  static String getInitials(String name) {
    final clean = name.replaceAll(RegExp(r'\(.*?\)'), '').trim();
    final parts = clean
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);

    final textStyle = size == MemberAvatarSize.large
        ? theme.textTheme.headlineMedium?.copyWith(
            color: semantic.brandText,
            fontWeight: FontWeight.w600,
          )
        : theme.textTheme.titleMedium?.copyWith(
            color: semantic.brandText,
            fontWeight: FontWeight.w600,
          );

    return CircleAvatar(
      radius: size.radius,
      backgroundColor: theme.colorScheme.primary.withValues(
        alpha: AppColors.avatarTintAlpha,
      ),
      child: Text(getInitials(name), style: textStyle),
    );
  }
}
