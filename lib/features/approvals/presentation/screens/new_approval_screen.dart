import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../domain/approval_exception.dart';
import '../../domain/approval_validators.dart';
import '../providers/approvals_providers.dart';

class NewApprovalScreen extends ConsumerStatefulWidget {
  const NewApprovalScreen({super.key});

  @override
  ConsumerState<NewApprovalScreen> createState() => _NewApprovalScreenState();
}

class _NewApprovalScreenState extends ConsumerState<NewApprovalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _payee = TextEditingController();
  final _description = TextEditingController();
  final _amountFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _payeeFocus = FocusNode();
  final _idempotencySlot = IdempotencySlot();
  ActivityKind _kind = ActivityKind.withdrawal;
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _payee.dispose();
    _description.dispose();
    _amountFocus.dispose();
    _titleFocus.dispose();
    _payeeFocus.dispose();
    super.dispose();
  }

  String? _amountError(String? value) =>
      _submitted ? validateAmountInput(value) : null;

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      _amountFocus.requestFocus();
      return;
    }
    final money = parseRupeesInput(_amount.text);
    if (money == null) return;
    final fingerprint =
        '${_kind.name}|${money.paisa}|${_title.text.trim()}|${_payee.text.trim()}|${_description.text.trim()}';
    final key = _idempotencySlot.getOrCreateKey(fingerprint);
    try {
      final result = await ref
          .read(createApprovalControllerProvider.notifier)
          .create(
            kind: _kind,
            amount: money,
            title: _title.text,
            payee: _payee.text,
            description: _description.text,
            idempotencyKey: key,
          );
      _idempotencySlot.reset();
      if (!mounted || result == null) return;
      context.pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Request submitted')));
    } on ApprovalException catch (error) {
      _idempotencySlot.reset();
      setState(() {
        _error = switch (error.code) {
          ApprovalErrorCode.insufficientBalance =>
            "The request is more than the group's verified balance.",
          ApprovalErrorCode.notEnoughMembers =>
            'At least two members are needed to ask for approval.',
          ApprovalErrorCode.invalidInput => 'Check the details and try again.',
          _ => 'We couldn’t submit your request. Please try again.',
        };
      });
    } on ApiException catch (e) {
      if (isUnknownOutcome(e)) {
        _idempotencySlot.onUnknownOutcome();
      } else {
        _idempotencySlot.reset();
      }
      setState(() {
        _error = e.code == 'idempotency_conflict'
            ? e.message
            : 'We couldn’t submit your request. Please try again.';
      });
    } catch (_) {
      _idempotencySlot.reset();
      setState(() {
        _error = "You can't create requests for this group.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(dashboardSummaryProvider).value;
    final inFlight = ref.watch(createApprovalControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('New request')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: AppSpacing.screenPadding,
            children: [
              const Card(
                child: Padding(
                  padding: AppSpacing.screenPadding,
                  child: Text(
                    'Members will vote on your request. If it is approved, a treasurer pays it outside the app and records it. Nothing is paid until then.',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              SegmentedButton<ActivityKind>(
                segments: const [
                  ButtonSegment(
                    value: ActivityKind.withdrawal,
                    label: Text('Withdrawal'),
                  ),
                  ButtonSegment(
                    value: ActivityKind.expense,
                    label: Text('Expense'),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (value) =>
                    setState(() => _kind = value.first),
              ),
              const SizedBox(height: AppSpacing.s16),
              if (balance != null)
                Text(
                  'Group verified balance: ${balance.verifiedBalance.formatted}',
                ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.s12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s12),
              TextFormField(
                controller: _amount,
                focusNode: _amountFocus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  prefixText: 'NPR ',
                ),
                validator: _amountError,
                autovalidateMode: _submitted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
              ),
              const SizedBox(height: AppSpacing.s12),
              TextFormField(
                controller: _title,
                focusNode: _titleFocus,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (value) =>
                    _submitted ? validateApprovalTitle(value) : null,
              ),
              const SizedBox(height: AppSpacing.s12),
              TextFormField(
                controller: _payee,
                focusNode: _payeeFocus,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Payee',
                  helperText: 'Who will be paid',
                ),
                validator: (value) =>
                    _submitted ? validateApprovalPayee(value) : null,
              ),
              const SizedBox(height: AppSpacing.s12),
              TextFormField(
                controller: _description,
                maxLength: 300,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Optional',
                ),
                validator: (value) =>
                    _submitted ? validateApprovalDescription(value) : null,
              ),
              const SizedBox(height: AppSpacing.s16),
              AppPrimaryButton(
                label: 'Submit request',
                isLoading: inFlight,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
