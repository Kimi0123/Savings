import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../domain/group_validators.dart';
import '../providers/create_group_providers.dart';

/// Form for creating the authenticated user's first group.
class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});
  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _contribution = TextEditingController();
  final _nameFocus = FocusNode();
  final _contributionFocus = FocusNode();
  final _dueDayFocus = FocusNode();
  int? _dueDay;
  bool _submitted = false;
  String? _error;
  String? _idempotencyKey;

  @override
  void dispose() {
    _name.dispose();
    _contribution.dispose();
    _nameFocus.dispose();
    _contributionFocus.dispose();
    _dueDayFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(createGroupControllerProvider)) {
      return;
    }
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (validateGroupName(_name.text) != null) {
        _nameFocus.requestFocus();
      } else if (validateMonthlyContribution(_contribution.text) != null) {
        _contributionFocus.requestFocus();
      } else {
        _dueDayFocus.requestFocus();
      }
      return;
    }
    final contribution = parseMonthlyContribution(_contribution.text)!;
    _idempotencyKey ??= generateIdempotencyKey();
    try {
      await ref
          .read(createGroupControllerProvider.notifier)
          .create(
            name: _name.text.trim(),
            contribution: contribution,
            dueDay: _dueDay!,
            idempotencyKey: _idempotencyKey,
          );
      _idempotencyKey = null;
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = "We couldn't create your group. Please try again.",
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final submitting = ref.watch(createGroupControllerProvider);
    final preview = parseMonthlyContribution(_contribution.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Create a group')),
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
                    TextFormField(
                      controller: _name,
                      focusNode: _nameFocus,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => _idempotencyKey = null,
                      decoration: const InputDecoration(
                        labelText: 'Group name',
                      ),
                      validator: validateGroupName,
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    TextFormField(
                      controller: _contribution,
                      focusNode: _contributionFocus,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) {
                        _idempotencyKey = null;
                        setState(() {});
                      },
                      decoration: const InputDecoration(
                        labelText: 'Monthly contribution per member',
                        prefixText: 'NPR ',
                        helperText:
                            'Whole rupees. Each member contributes this every month.',
                      ),
                      validator: validateMonthlyContribution,
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    DropdownButtonFormField<int>(
                      initialValue: _dueDay,
                      focusNode: _dueDayFocus,
                      decoration: const InputDecoration(
                        labelText: 'Due day each month',
                        helperText:
                            'Contributions are due on this day (1 to 28).',
                      ),
                      items: [
                        for (var day = 1; day <= 28; day++)
                          DropdownMenuItem(value: day, child: Text('$day')),
                      ],
                      onChanged: submitting
                          ? null
                          : (value) => setState(() {
                              _idempotencyKey = null;
                              _dueDay = value;
                            }),
                      validator: validateDueDay,
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    const Text('Currency: NPR'),
                    if (preview != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s12),
                        child: Text(
                          'Monthly target with you alone: ${preview.formatted}; it grows as members join.',
                        ),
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
                      label: 'Create group',
                      isLoading: submitting,
                      onPressed: submitting ? null : _submit,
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
