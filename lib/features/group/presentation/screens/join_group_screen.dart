import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../domain/invitation_code.dart';
import '../../domain/repositories/invitations_repository.dart';
import '../providers/invitations_providers.dart';

class _InvitationCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final value = normalizeInvitationCode(newValue.text);
    final clipped = value.length > invitationCodeLength
        ? value.substring(0, invitationCodeLength)
        : value;
    final formatted = formatInvitationCode(clipped);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class JoinGroupScreen extends ConsumerStatefulWidget {
  const JoinGroupScreen({super.key});
  @override
  ConsumerState<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends ConsumerState<JoinGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _submitted = false;
  String? _error;
  String? _idempotencyKey;
  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(joinInvitationControllerProvider)) {
      return;
    }
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      _focus.requestFocus();
      return;
    }
    _idempotencyKey ??= generateIdempotencyKey();
    try {
      final normalized = normalizeInvitationCode(_controller.text);
      await ref
          .read(joinInvitationControllerProvider.notifier)
          .accept(normalized, idempotencyKey: _idempotencyKey);
      _idempotencyKey = null;
    } on InvitationException catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error.code) {
            InvitationErrorCode.invalidCode =>
              "This invitation code isn't valid or has expired.",
            InvitationErrorCode.alreadyInGroup => 'You are already in a group.',
            InvitationErrorCode.tooManyAttempts =>
              'Too many attempts. Try again in a few minutes.',
          },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(joinInvitationControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Join a group')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.authContentMaxWidth,
              ),
              child: Form(
                key: _formKey,
                autovalidateMode: _submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Enter the invitation code the group owner shared with you.',
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    TextFormField(
                      controller: _controller,
                      focusNode: _focus,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _idempotencyKey = null,
                      onFieldSubmitted: (_) => _submit(),
                      inputFormatters: [_InvitationCodeFormatter()],
                      decoration: const InputDecoration(
                        labelText: 'Invitation code',
                      ),
                      validator: validateInvitationCode,
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(_error!),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.s24),
                    AppPrimaryButton(
                      label: 'Join group',
                      isLoading: loading,
                      onPressed: loading ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
