import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider returning a function that yields the current [DateTime].
///
/// Overridable in tests to establish deterministic reference dates.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
