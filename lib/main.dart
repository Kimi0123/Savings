import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

/// Entry point of the Broke Travelers application.
///
/// Wraps the root widget in [ProviderScope] to enable Riverpod
/// state management throughout the entire application tree.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: BrokeTravelersApp()));
}
