import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../shared/widgets/app_empty_state.dart';

/// Screen representing the Members tab.
class MembersScreen extends StatelessWidget {
  /// Creates a const [MembersScreen].
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Members')),
      body: const AppEmptyState(
        icon: LucideIcons.users,
        title: 'Members',
        message: 'Group members and roles will appear here.',
      ),
    );
  }
}
