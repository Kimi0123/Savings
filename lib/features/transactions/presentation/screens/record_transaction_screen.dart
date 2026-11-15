import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_config.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/api/idempotency_key.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../shared/enums/activity_kind.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/enums/payment_method.dart';
import '../../../../shared/models/money_parser.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/transaction_recording_exception.dart';
import '../../domain/transaction_validators.dart';
import '../providers/transactions_providers.dart';

class _RupeeInputFormatter extends TextInputFormatter {
  static final _pattern = RegExp(r'^\d*(?:\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => _pattern.hasMatch(newValue.text) ? newValue : oldValue;
}

/// Screen for recording a verified interest or expense entry.
class RecordTransactionScreen extends ConsumerStatefulWidget {
  /// Creates the record transaction screen.
  const RecordTransactionScreen({super.key});

  @override
  ConsumerState<RecordTransactionScreen> createState() =>
      _RecordTransactionScreenState();
}

class _RecordTransactionScreenState
    extends ConsumerState<RecordTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  final _noteController = TextEditingController();
  final _amountFocus = FocusNode();
  final _titleFocus = FocusNode();
  late DateTime _date;
  ActivityKind _kind = ActivityKind.interest;
  PaymentMethod? _method;
  String? _error;
  bool _submitted = false;
  final _idempotencySlot = IdempotencySlot();

  DateTime get _today {
    final now = ref.read(clockProvider)();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _date = _today;
    _amountController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _amountController
      ..removeListener(_rebuild)
      ..dispose();
    _titleController.dispose();
    _noteController.dispose();
    _amountFocus.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _selectDate() async {
    // In API mode, the server rejects occurredAt older than 366 days *with
    // time of day* (src/domain/transaction-validators.ts). Since we serialize
    // occurredAt as NPT 00:00, today-366 is below the cutoff after midnight
    // NPT; use today-365 in API mode to stay within the window.
    // In mock mode there is no server-side window; keep today-366 exactly.
    final apiEnabled = ref.read(apiEnabledProvider);
    final firstDate = _today.subtract(Duration(days: apiEnabled ? 365 : 366));
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: firstDate,
      lastDate: _today,
      helpText: 'Select transaction date',
    );
    if (selected != null) setState(() => _date = selected);
  }

  void _focusFirstInvalid() {
    if (validateAmountInput(_amountController.text) != null) {
      _amountFocus.requestFocus();
    } else if (validateTransactionTitle(_titleController.text) != null) {
      _titleFocus.requestFocus();
    }
  }

  String? _amountError(String? value) =>
      _submitted ? validateAmountInput(value) : null;

  String? _titleError(String? value) =>
      _submitted ? validateTransactionTitle(value) : null;

  Future<void> _save() async {
    if (ref.read(recordTransactionControllerProvider)) return;
    setState(() {
      _submitted = true;
      _error = null;
    });
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      _focusFirstInvalid();
      return;
    }
    final amount = parseRupeesInput(_amountController.text);
    if (amount == null) {
      _amountFocus.requestFocus();
      return;
    }
    final method = _kind == ActivityKind.expense ? _method : null;
    final fingerprint =
        '${_kind.name}|${amount.paisa}|${_date.year}-${_date.month}-${_date.day}|${_titleController.text.trim()}|${_noteController.text.trim()}|${method?.name ?? ''}';
    final key = _idempotencySlot.getOrCreateKey(fingerprint);
    try {
      await ref
          .read(recordTransactionControllerProvider.notifier)
          .record(
            kind: _kind,
            amount: amount,
            occurredAt: _date,
            title: _titleController.text.trim(),
            note: _noteController.text,
            method: method,
            idempotencyKey: key,
          );
      _idempotencySlot.reset();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Transaction recorded')),
      );
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        _idempotencySlot.onNetworkError();
      } else {
        _idempotencySlot.reset();
      }
      setState(() {
        _error = e.code == 'idempotency_conflict'
            ? e.message
            : "We couldn't record the transaction. Please try again.";
      });
    } on TransactionRecordingException catch (error) {
      _idempotencySlot.reset();
      setState(() {
        _error = switch (error.code) {
          TransactionRecordingErrorCode.insufficientBalance =>
            "The group's verified balance is too low for this expense.",
          TransactionRecordingErrorCode.invalidInput =>
            'Check the details and try again.',
          _ => "We couldn't record the transaction. Please try again.",
        };
      });
    } on PermissionDeniedException {
      _idempotencySlot.reset();
      setState(() {
        _error = "You can't record transactions for this group.";
      });
    } on GroupAccessException {
      _idempotencySlot.reset();
      setState(() {
        _error = "You can't record transactions for this group.";
      });
    } on Exception {
      _idempotencySlot.reset();
      setState(() {
        _error = "We couldn't record the transaction. Please try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Record transaction')),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => AppErrorState(
          message: "We couldn't load your profile. Please try again.",
          onRetry: () => ref.invalidate(profileProvider),
        ),
        data: (profile) => profile.roles.contains(GroupRole.treasurer)
            ? _buildForm()
            : const Center(
                child: Text("You can't record transactions for this group."),
              ),
      ),
    );
  }

  Widget _buildForm() {
    final dashboardAsync = ref.watch(dashboardSummaryProvider);
    final inFlight = ref.watch(recordTransactionControllerProvider);
    final amount = parseRupeesInput(_amountController.text);
    final balance = switch (dashboardAsync) {
      AsyncData(:final value) => value.verifiedBalance,
      _ => null,
    };
    final after = balance == null || amount == null
        ? null
        : _kind == ActivityKind.expense
        ? balance - amount
        : balance + amount;
    final tooLarge = after?.isNegative ?? false;

    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.authContentMaxWidth,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.s16),
                    child: Text(
                      "Recorded entries can't be edited or deleted. If you make a mistake, reverse the entry and record it again.",
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                SegmentedButton<ActivityKind>(
                  segments: const [
                    ButtonSegment(
                      value: ActivityKind.interest,
                      label: Text('Interest'),
                    ),
                    ButtonSegment(
                      value: ActivityKind.expense,
                      label: Text('Expense'),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (value) => setState(() {
                    _kind = value.first;
                  }),
                ),
                const SizedBox(height: AppSpacing.s16),
                TextFormField(
                  controller: _amountController,
                  focusNode: _amountFocus,
                  autovalidateMode: _submitted
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    prefixText: 'NPR ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [_RupeeInputFormatter()],
                  autocorrect: false,
                  validator: _amountError,
                ),
                const SizedBox(height: AppSpacing.s12),
                Semantics(
                  label: 'Date',
                  child: TextFormField(
                    readOnly: true,
                    key: ValueKey(_date),
                    initialValue: DateFormat('d MMM y').format(_date),
                    decoration: const InputDecoration(labelText: 'Date'),
                    onTap: _selectDate,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                TextFormField(
                  controller: _titleController,
                  focusNode: _titleFocus,
                  textInputAction: TextInputAction.next,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: _titleError,
                ),
                const SizedBox(height: AppSpacing.s12),
                TextFormField(
                  controller: _noteController,
                  maxLength: 200,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                  validator: (value) =>
                      _submitted ? validateTransactionNote(value) : null,
                ),
                if (_kind == ActivityKind.expense) ...[
                  const SizedBox(height: AppSpacing.s12),
                  DropdownButtonFormField<PaymentMethod?>(
                    initialValue: _method,
                    decoration: const InputDecoration(
                      labelText: 'Payment method (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<PaymentMethod?>(
                        value: null,
                        child: Text('Not specified'),
                      ),
                      ...PaymentMethod.values.map(
                        (method) => DropdownMenuItem<PaymentMethod?>(
                          value: method,
                          child: Text(method.label),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _method = value),
                  ),
                ],
                if (balance != null) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Text('Current verified balance: ${balance.formatted}'),
                  if (after != null) Text('Balance after: ${after.formatted}'),
                  if (tooLarge)
                    Text(
                      'This is more than the verified balance.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.s16),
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
                const SizedBox(height: AppSpacing.s24),
                AppPrimaryButton(
                  label: 'Record transaction',
                  isLoading: inFlight,
                  onPressed: _save,
                ),
                SizedBox(
                  height:
                      MediaQuery.viewInsetsOf(context).bottom + AppSpacing.s24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
