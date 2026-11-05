import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../shared/widgets/app_empty_state.dart';

/// Screen representing the Activity and transaction history tab.
class ActivityScreen extends StatelessWidget {
  /// Creates a const [ActivityScreen].
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: const AppEmptyState(
        icon: LucideIcons.activity,
        title: 'Activity',
        message: 'Contributions and transactions will appear here.',
      ),
    );
  }
}
