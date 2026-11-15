import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/enums/payment_status.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../contributions/domain/entities/contribution_obligation.dart';
import '../../../contributions/domain/entities/contribution_period.dart';
import '../../../contributions/presentation/providers/contributions_providers.dart';
import '../../domain/payment_submission_exception.dart';
import '../../domain/payment_validators.dart';
import '../providers/payments_providers.dart';

const _loadError =
    "We couldn't load this period. Check your connection and try again.";
const _submitError = "We couldn't submit your payment. Please try again.";
const _ineligibleMessage = "You can't submit a payment for this period.";

bool _canSubmit(PaymentStatus status) =>
    status == PaymentStatus.notSubmitted ||
    status == PaymentStatus.overdue ||
    status == PaymentStatus.rejected;

/// Lets an eligible member record an out-of-app payment for a contribution period.
class SubmitPaymentScreen extends ConsumerStatefulWidget {
  /// Period identifier formatted as `YYYY-MM`.
  final String periodId;

  /// Creates a [SubmitPaymentScreen].
  const SubmitPaymentScreen({super.key, required this.periodId});

  @override
  ConsumerState<SubmitPaymentScreen> createState() =>
      _SubmitPaymentScreenState();
}

class _SubmitPaymentScreenState extends ConsumerState<SubmitPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _referenceController = TextEditingController();
  final _noteController = TextEditingController();
  final _referenceFocus = FocusNode();
  final _noteFocus = FocusNode();
  PaymentMethod _method = PaymentMethod.esewa;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  String? _errorMessage;
  final _idempotencySlot = IdempotencySlot();

  @override
  void dispose() {
    _referenceController.dispose();
    _noteController.dispose();
    _referenceFocus.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(submitPaymentControllerProvider)) return;
    setState(() {
      _errorMessage = null;
      _autovalidateMode = AutovalidateMode.onUserInteraction;
    });
    if (!_formKey.currentState!.validate()) {
      if (_method != PaymentMethod.cash &&
          validatePaymentReference(_method, _referenceController.text) !=
              null) {
        _referenceFocus.requestFocus();
      } else {
        _noteFocus.requestFocus();
      }
      return;
    }

    final fingerprint =
        '${widget.periodId}|${_method.name}|${_referenceController.text.trim()}|${_noteController.text.trim()}';
    final key = _idempotencySlot.getOrCreateKey(fingerprint);

    try {
      await ref
          .read(submitPaymentControllerProvider.notifier)
          .submit(
            periodId: widget.periodId,
            method: _method,
            reference: _referenceController.text,
            note: _noteController.text,
            idempotencyKey: key,
          );
      _idempotencySlot.reset();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Payment submitted for verification')),
      );
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        _idempotencySlot.onNetworkError();
      } else {
        _idempotencySlot.reset();
      }
      if (mounted) setState(() => _errorMessage = _messageFor(e));
    } catch (error) {
      _idempotencySlot.reset();
      if (mounted) setState(() => _errorMessage = _messageFor(error));
    }
  }

  String _messageFor(Object error) {
    if (error is GroupAccessException) {
      return "You can't submit payments for this group.";
    }
    if (error is PaymentSubmissionException) {
      return switch (error.code) {
        PaymentSubmissionErrorCode.notObligated ||
        PaymentSubmissionErrorCode.periodNotOpen => _ineligibleMessage,
        PaymentSubmissionErrorCode.alreadySubmitted =>
          'A payment for this period has already been submitted.',
        PaymentSubmissionErrorCode.duplicateReference =>
          'This reference has already been used for another payment.',
        PaymentSubmissionErrorCode.invalidInput =>
          'Check the payment details and try again.',
      };
    }
    if (error is ApiException && error.code == 'idempotency_conflict') {
      return error.message;
    }
    return _submitError;
  }

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(contributionPeriodProvider(widget.periodId));
    return Scaffold(
      appBar: AppBar(title: const Text('Submit payment')),
      body: period.when(
        loading: () => const _SubmitPaymentSkeleton(),
        error: (_, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppErrorState(
              message: _loadError,
              onRetry: () =>
                  ref.invalidate(contributionPeriodProvider(widget.periodId)),
            ),
          ],
        ),
        data: (detail) {
          if (detail == null) {
            return const _EmptyResult(
              title: 'Period not found',
              message: 'This contribution period is unavailable.',
              icon: Icons.search_off,
            );
          }
          ContributionObligation? obligation;
          for (final item in detail.obligations) {
            if (item.isCurrentUser) {
              obligation = item;
              break;
            }
          }
          if (obligation == null || !_canSubmit(obligation.status)) {
            return const _EmptyResult(
              title: _ineligibleMessage,
              message: 'Choose a period you are eligible to submit.',
              icon: Icons.lock_outline,
            );
          }
          return _buildForm(context, obligation, detail);
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    ContributionObligation obligation,
    ContributionPeriodDetail detail,
  ) => SingleChildScrollView(
    padding: AppSpacing.screenPadding,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppSpacing.authContentMaxWidth,
        ),
        child: Form(
          key: _formKey,
          autovalidateMode: _autovalidateMode,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                DateFormat('MMMM y').format(detail.summary.month),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.s16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Amount'),
                      Flexible(
                        child: Text(
                          obligation.expected.formatted,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Text(
                'Payment method',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              RadioGroup<PaymentMethod>(
                groupValue: _method,
                onChanged: (value) {
                  if (value != null) setState(() => _method = value);
                },
                child: Column(
                  children: [
                    for (final method in PaymentMethod.values)
                      RadioListTile<PaymentMethod>(
                        value: method,
                        title: Text(method.label),
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              if (_method != PaymentMethod.cash)
                TextFormField(
                  key: const ValueKey('payment-reference'),
                  controller: _referenceController,
                  focusNode: _referenceFocus,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Transaction ID or reference',
                  ),
                  validator: (_) => validatePaymentReference(
                    _method,
                    _referenceController.text,
                  ),
                  onFieldSubmitted: (_) => _noteFocus.requestFocus(),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.s12),
                  child: Text('Optional for cash'),
                ),
              TextFormField(
                controller: _noteController,
                focusNode: _noteFocus,
                textInputAction: TextInputAction.newline,
                minLines: 1,
                maxLines: 3,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                validator: (_) => validatePaymentNote(_noteController.text),
              ),
              const SizedBox(height: AppSpacing.s12),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.s16),
                  child: Text(
                    'Broke Travelers does not move money. Pay your treasurer outside the app, then record it here. It counts toward the group balance only after the treasurer verifies it.',
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.s12),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s16),
              AppPrimaryButton(
                label: 'Submit for verification',
                isLoading: ref.watch(submitPaymentControllerProvider),
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _EmptyResult extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  const _EmptyResult({
    required this.title,
    required this.message,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [AppEmptyState(icon: icon, title: title, message: message)],
  );
}

class _SubmitPaymentSkeleton extends StatelessWidget {
  const _SubmitPaymentSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;
    return ListView(
      padding: AppSpacing.screenPadding,
      children: [
        for (var index = 0; index < AppSpacing.skeletonRowCount; index++) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Container(
                height: AppSpacing.s24,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}
