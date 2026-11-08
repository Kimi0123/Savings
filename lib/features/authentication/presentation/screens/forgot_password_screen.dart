/// Forgot password screen for requesting password reset instructions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../domain/auth_validators.dart';
import '../providers/auth_providers.dart';

/// Screen allowing users to request password reset instructions.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  /// Creates a const [ForgotPasswordScreen].
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailFocusNode = FocusNode();

  bool _submitting = false;
  bool _submitted = false;
  bool _autoValidate = false;

  @override
  void dispose() {
    _emailController.dispose();
    _emailFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_autoValidate) {
      setState(() => _autoValidate = true);
    }
    if (!_formKey.currentState!.validate()) {
      if (AuthValidators.validateEmail(_emailController.text) != null) {
        _emailFocusNode.requestFocus();
      }
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .sendPasswordReset(email: _emailController.text.trim());
      if (mounted) {
        setState(() => _submitted = true);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semanticColors =
        theme.extension<AppSemanticColors>() ?? AppSemanticColors.light;

    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.authContentMaxWidth,
              ),
              child: _submitted
                  ? _buildConfirmationView(theme, semanticColors)
                  : _buildRequestForm(theme),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestForm(ThemeData theme) {
    return Form(
      key: _formKey,
      autovalidateMode: _autoValidate
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "Enter the email associated with your account and we'll send you instructions to reset your password.",
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s24),
          TextFormField(
            controller: _emailController,
            focusNode: _emailFocusNode,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'you@example.com',
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            validator: AuthValidators.validateEmail,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpacing.s24),
          AppPrimaryButton(
            label: 'Send reset link',
            onPressed: _submit,
            isLoading: _submitting,
          ),
          const SizedBox(height: AppSpacing.s16),
          Center(
            child: TextButton(
              onPressed: _submitting ? null : () => context.pop(),
              child: const Text('Remembered your password? Sign in'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationView(
    ThemeData theme,
    AppSemanticColors semanticColors,
  ) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: CircleAvatar(
            radius: AppSpacing.s32,
            backgroundColor: AppColors.primary.withValues(
              alpha: AppColors.avatarTintAlpha,
            ),
            child: Icon(
              LucideIcons.mailCheck,
              size: AppSpacing.s32,
              color: semanticColors.brandText,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s24),
        Text(
          'Check your email',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          "If an account exists for that email, we've sent reset instructions.",
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s32),
        AppPrimaryButton(
          label: 'Back to sign in',
          onPressed: () => context.go(RouteNames.loginPath),
        ),
      ],
    );
  }
}
