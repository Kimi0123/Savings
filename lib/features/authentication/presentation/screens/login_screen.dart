/// Login screen for Broke Travelers authentication.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_config.dart';
import '../../../../core/mock/mock_auth_data.dart';
import '../../../../shared/widgets/app_mark.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../domain/auth_exception.dart';
import '../../domain/auth_validators.dart';
import '../auth_error_messages.dart';
import '../providers/auth_providers.dart';

/// Screen allowing users to sign in with email and password or use demo credentials.
class LoginScreen extends ConsumerStatefulWidget {
  /// Creates a const [LoginScreen].
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _autoValidate = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  void _fillDemoCredentials() {
    _emailController.text = MockAuthData.demoUserEmail;
    _passwordController.text = MockAuthData.demoUserPassword;
    _clearError();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    _clearError();
    if (!_autoValidate) {
      setState(() => _autoValidate = true);
    }
    if (!_formKey.currentState!.validate()) {
      if (AuthValidators.validateEmail(_emailController.text) != null) {
        _emailFocusNode.requestFocus();
      } else if (AuthValidators.validateLoginPassword(
            _passwordController.text,
          ) !=
          null) {
        _passwordFocusNode.requestFocus();
      }
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      // Route guard automatically redirects on authenticated state update.
    } on AuthException catch (e) {
      if (mounted) {
        _passwordController.clear();
        if (e.code == AuthErrorCode.emailNotVerified) {
          context.go(RouteNames.verifyEmailPath);
          return;
        }
        final message =
            authErrorMessage(e.code) ??
            'Something went wrong. Please try again.';
        setState(() => _errorMessage = message);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _submitGoogle() async {
    if (_submitting) return;
    _clearError();
    setState(() => _submitting = true);
    try {
      await ref.read(authControllerProvider.notifier).signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) {
        if (e.code == AuthErrorCode.emailNotVerified) {
          context.go(RouteNames.verifyEmailPath);
          return;
        }
        final message = authErrorMessage(e.code);
        if (message != null) {
          setState(() => _errorMessage = message);
        }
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.authContentMaxWidth,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppMark(size: AppSpacing.appMarkSize)),
                  const SizedBox(height: AppSpacing.s16),
                  Text(
                    'Welcome back',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'Sign in to continue recordkeeping with your group.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s32),
                  Form(
                    key: _formKey,
                    autovalidateMode: _autoValidate
                        ? AutovalidateMode.onUserInteraction
                        : AutovalidateMode.disabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          validator: AuthValidators.validateEmail,
                          onChanged: (_) => _clearError(),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        TextFormField(
                          controller: _passwordController,
                          focusNode: _passwordFocusNode,
                          obscureText: _obscurePassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          validator: AuthValidators.validateLoginPassword,
                          onChanged: (_) => _clearError(),
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                              ),
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _submitting
                                ? null
                                : () => context.push(
                                    RouteNames.forgotPasswordPath,
                                  ),
                            child: const Text('Forgot password?'),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: AppSpacing.s12),
                          Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.s12,
                                vertical: AppSpacing.s8,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusControl,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.alertCircle,
                                    size: AppSpacing.iconSmall,
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: AppSpacing.s8),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onErrorContainer,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s16),
                        AppPrimaryButton(
                          label: 'Sign in',
                          onPressed: _submit,
                          isLoading: _submitting,
                        ),
                        // "Continue with Google" only shown when API is enabled.
                        if (ref.watch(apiEnabledProvider)) ...[
                          const SizedBox(height: AppSpacing.s12),
                          OutlinedButton.icon(
                            onPressed: _submitting ? null : _submitGoogle,
                            icon: const Icon(
                              LucideIcons.globe,
                              size: AppSpacing.s16,
                            ),
                            label: const Text('Continue with Google'),
                          ),
                        ],
                        if (kDebugMode) ...[
                          const SizedBox(height: AppSpacing.s12),
                          TextButton.icon(
                            onPressed: _submitting
                                ? null
                                : _fillDemoCredentials,
                            icon: const Icon(
                              LucideIcons.sparkles,
                              size: AppSpacing.s16,
                            ),
                            label: const Text('Use demo account'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        "Don't have an account?",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextButton(
                        onPressed: _submitting
                            ? null
                            : () => context.pushReplacement(
                                RouteNames.registerPath,
                              ),
                        child: const Text('Create one'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
