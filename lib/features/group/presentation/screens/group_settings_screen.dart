import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/group_validation_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/group_validators.dart';
import '../providers/group_providers.dart';

class GroupSettingsScreen extends ConsumerStatefulWidget {
  const GroupSettingsScreen({super.key});
  @override
  ConsumerState<GroupSettingsScreen> createState() =>
      _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends ConsumerState<GroupSettingsScreen> {
  final _key = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  final _dueDayFocus = FocusNode();
  bool _loaded = false;
  bool _submitted = false;
  int? _dueDay;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _dueDayFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(groupProvider);
    final profile = ref.watch(profileProvider);
    final saving = ref.watch(updateGroupSettingsControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Group settings')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => AppErrorState(
          message:
              "We couldn't load your group. Check your connection and try again.",
          onRetry: () => ref.invalidate(groupProvider),
        ),
        data: (group) {
          if (profile.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (profile.hasError) {
            return AppErrorState(
              message:
                  "We couldn't load your group. Check your connection and try again.",
              onRetry: () {
                ref.invalidate(groupProvider);
                ref.invalidate(profileProvider);
              },
            );
          }
          if (profile.asData?.value.roles.contains(GroupRole.owner) != true) {
            return const Center(
              child: Text("You can't change this group's settings."),
            );
          }
          if (!_loaded) {
            _loaded = true;
            _name.text = group.name;
            _dueDay = group.dueDay;
          }
          final changed =
              _name.text.trim() != group.name || _dueDay != group.dueDay;
          Future<void> save() async {
            if (!changed || saving) return;
            setState(() {
              _submitted = true;
              _error = null;
            });
            final nameError = validateGroupName(_name.text);
            final dueDayError = validateDueDay(_dueDay);
            if (!(_key.currentState?.validate() ?? false)) {
              if (nameError != null) {
                _nameFocus.requestFocus();
              } else if (dueDayError != null) {
                _dueDayFocus.requestFocus();
              }
              return;
            }
            try {
              await ref
                  .read(updateGroupSettingsControllerProvider.notifier)
                  .update(name: _name.text.trim(), dueDay: _dueDay!);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Group settings saved')),
                );
                Navigator.pop(context);
              }
            } catch (error) {
              if (context.mounted) {
                setState(() {
                  _error = switch (error) {
                    PermissionDeniedException() || GroupAccessException() =>
                      "You can't change this group's settings.",
                    GroupValidationException() =>
                      'Check the highlighted fields.',
                    _ => "We couldn't save your changes. Please try again.",
                  };
                });
              }
            }
          }

          return SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.authContentMaxWidth,
                ),
                child: Form(
                  key: _key,
                  autovalidateMode: _submitted
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        Semantics(liveRegion: true, child: Text(_error!)),
                        const SizedBox(height: AppSpacing.s16),
                      ],
                      TextFormField(
                        controller: _name,
                        focusNode: _nameFocus,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Group name',
                        ),
                        validator: validateGroupName,
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      DropdownButtonFormField<int>(
                        initialValue: _dueDay,
                        focusNode: _dueDayFocus,
                        decoration: const InputDecoration(
                          labelText: 'Due day each month',
                        ),
                        items: [
                          for (var day = 1; day <= 28; day++)
                            DropdownMenuItem(value: day, child: Text('$day')),
                        ],
                        onChanged: (value) => setState(() => _dueDay = value),
                        validator: validateDueDay,
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      Text(
                        'Monthly contribution: ${group.monthlyContribution.formatted}',
                      ),
                      const Text(
                        'Changing the contribution amount is not available yet. Past months keep the amount they were recorded with.',
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      AppPrimaryButton(
                        label: 'Save changes',
                        isLoading: saving,
                        onPressed: changed && !saving ? save : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
