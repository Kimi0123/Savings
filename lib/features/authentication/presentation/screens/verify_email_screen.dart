/// Email verification screen for accounts awaiting email confirmation.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_semantic_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../domain/auth_exception.dart';
import '../auth_error_messages.dart';
import '../providers/auth_providers.dart';

/// Screen displayed when an account requires email verification before accessing the app.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  /// Creates a [VerifyEmailScreen].
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  String? _email;
  bool _verifying = false;
  bool _resending = false;
  String? _errorMessage;
  String? _infoMessage;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkIdentity());
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkIdentity() async {
    try {
      final gateway = ref.read(authGatewayProvider);
      final identity = await gateway.currentIdentity();
      if (!mounted) return;
      if (identity == null) {
        context.go(RouteNames.loginPath);
        return;
      }
      setState(() {
        _email = identity.email;
      });
    } catch (_) {
      if (mounted) {
        context.go(RouteNames.loginPath);
      }
    }
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_cooldownSeconds <= 1) {
          _cooldownSeconds = 0;
          timer.cancel();
        } else {
          _cooldownSeconds--;
        }
      });
    });
  }

  Future<void> _completeVerification() async {
    if (_verifying) return;
    setState(() {
      _verifying = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .completeEmailVerification();
      // On success, state transitions to Authenticated and router guard navigates.
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              authErrorMessage(e.code) ??
              'Something went wrong. Please try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Something went wrong. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _verifying = false);
      }
    }
  }

  Future<void> _resendEmail() async {
    if (_resending || _cooldownSeconds > 0) return;
    setState(() {
      _resending = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).resendVerificationEmail();
      if (mounted) {
        _startCooldown(60);
        setState(() {
          _infoMessage = 'Verification email sent. Please check your inbox.';
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              authErrorMessage(e.code) ??
              'Something went wrong. Please try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Something went wrong. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _resending = false);
      }
    }
  }

  Future<void> _signOutAndLogin() async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
    } catch (_) {
      // Best-effort sign out
    }
    if (mounted) {
      context.go(RouteNames.loginPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semanticColors =
        theme.extension<AppSemanticColors>() ?? AppSemanticColors.light;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify email'),
        automaticallyImplyLeading: false,
      ),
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
                    'Verify your email',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    _email != null && _email!.isNotEmpty
                        ? "We've sent a verification link to $_email. Please check your inbox and tap the link to continue."
                        : "We've sent a verification link to your email address. Please check your inbox and tap the link to continue.",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (_infoMessage != null) ...[
                    const SizedBox(height: AppSpacing.s16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s12,
                        vertical: AppSpacing.s8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.checkCircle,
                            size: AppSpacing.iconSmall,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: AppSpacing.s8),
                          Expanded(
                            child: Text(
                              _infoMessage!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.s16),
                    Container(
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
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s24),
                  AppPrimaryButton(
                    label: "I've verified my email",
                    onPressed: _completeVerification,
                    isLoading: _verifying,
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  OutlinedButton(
                    onPressed:
                        (_verifying || _resending || _cooldownSeconds > 0)
                        ? null
                        : _resendEmail,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.minTapTarget,
                      ),
                    ),
                    child: Text(
                      _cooldownSeconds > 0
                          ? 'Resend email in ${_cooldownSeconds}s'
                          : 'Resend email',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Center(
                    child: TextButton(
                      onPressed: (_verifying || _resending)
                          ? null
                          : _signOutAndLogin,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          AppSpacing.minTapTarget,
                          AppSpacing.minTapTarget,
                        ),
                      ),
                      child: const Text('Use a different account'),
                    ),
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
