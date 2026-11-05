import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../shared/widgets/app_empty_state.dart';

/// Primary dashboard screen representing the Home tab.
class HomeScreen extends StatelessWidget {
  /// Creates a const [HomeScreen].
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: const AppEmptyState(
        icon: LucideIcons.house,
        title: 'Home',
        message: 'Your group overview will appear here.',
      ),
    );
  }
}
