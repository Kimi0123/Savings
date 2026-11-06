/// Primary action button for Broke Travelers.
library;

import 'package:flutter/material.dart';

/// Primary filled button supporting loading indicator and disabled state.
class AppPrimaryButton extends StatelessWidget {
  /// The label displayed on the button.
  final String label;

  /// Callback when pressed, or null if disabled.
  final VoidCallback? onPressed;

  /// Whether an async operation is currently in progress.
  final bool isLoading;

  /// Creates a const [AppPrimaryButton].
  const AppPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.onPrimary,
              ),
            )
          : Text(label),
    );
  }
}
