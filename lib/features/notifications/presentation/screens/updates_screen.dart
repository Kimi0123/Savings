import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../shared/widgets/app_empty_state.dart';

/// Screen representing the Updates and announcements tab.
class UpdatesScreen extends StatelessWidget {
  /// Creates a const [UpdatesScreen].
  const UpdatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Updates')),
      body: const AppEmptyState(
        icon: LucideIcons.bell,
        title: 'Updates',
        message: 'Announcements and reminders will appear here.',
      ),
    );
  }
}
