import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/error/group_access_exception.dart';
import '../../../../core/error/permission_denied_exception.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../shared/models/money.dart';
import '../../../../shared/models/money_parser.dart';
import '../../../../shared/enums/group_role.dart';
import '../../../../shared/widgets/app_empty_state.dart';
import '../../../../shared/widgets/app_error_state.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/reconciliation.dart';
import '../providers/reports_providers.dart';

/// Bank reconciliation history and treasurer entry point.
class ReconciliationScreen extends ConsumerWidget {
  const ReconciliationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(reconciliationsProvider);
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bank reconciliation')),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => AppErrorState(
          message:
              "We couldn't load this report. Check your connection and try again.",
          onRetry: () => ref.invalidate(reconciliationsProvider),
        ),
        data: (items) => ListView(
          padding: AppSpacing.screenPadding,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.s16),
                child: Text(
                  'Compare the balance in your bank or wallet statement with the balance recorded in the app. The app never changes your records because of a mismatch.',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            profile.when(
              data: (value) => value.roles.contains(GroupRole.treasurer)
                  ? AppPrimaryButton(
                      label: 'Record reconciliation',
                      onPressed: () => _showForm(context, ref),
                    )
                  : const SizedBox.shrink(),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.s24),
                child: AppEmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'No reconciliations yet',
                  message: 'A treasurer can record the first comparison.',
                ),
              )
            else ...[
              const SizedBox(height: AppSpacing.s12),
              for (final item in items) _ReconciliationCard(item: item),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showForm(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ReconciliationForm(),
    );
  }
}

class _ReconciliationCard extends StatelessWidget {
  final Reconciliation item;

  const _ReconciliationCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final direction = item.isMatched
        ? 'matches'
        : item.difference.isNegative
        ? 'bank is lower'
        : 'bank is higher';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat('d MMM y').format(item.statementDate)),
            const SizedBox(height: AppSpacing.s8),
            Text('Bank balance: ${item.bankBalance.formatted}'),
            Text('Recorded balance: ${item.recordedBalance.formatted}'),
            Text(
              item.isMatched
                  ? 'Difference: matches'
                  : 'Difference: ${item.difference.formatted} ($direction)',
            ),
            const SizedBox(height: AppSpacing.s8),
            Row(
              children: [
                Icon(
                  item.isMatched
                      ? Icons.check_circle_outline
                      : Icons.error_outline,
                  size: AppSpacing.iconSmall,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.s4),
                Text(item.isMatched ? 'Matched' : 'Mismatch'),
              ],
            ),
            if (item.note != null) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(item.note!),
            ],
            const SizedBox(height: AppSpacing.s4),
            Text(
              'Recorded by ${item.recordedByName} on ${DateFormat('d MMM y').format(item.recordedAt)}',
              style: theme.textTheme.labelSmall,
            ),
            if (!item.isMatched) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                'The bank and the app differ. Check for payments not yet verified or entries not yet recorded.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReconciliationForm extends ConsumerStatefulWidget {
  const _ReconciliationForm();

  @override
  ConsumerState<_ReconciliationForm> createState() =>
      _ReconciliationFormState();
}

class _ReconciliationFormState extends ConsumerState<_ReconciliationForm> {
  late DateTime _date;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late final FocusNode _amountFocus;
  late final FocusNode _noteFocus;
  bool _submitted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _date = DateUtils.dateOnly(ref.read(clockProvider)());
    _amount = TextEditingController();
    _note = TextEditingController();
    _amountFocus = FocusNode();
    _noteFocus = FocusNode();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _amountFocus.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inFlight = ref.watch(recordReconciliationControllerProvider);
    final recorded = ref.watch(recordedBalanceProvider(_date));
    final parsed = parseRupeesInput(_amount.text);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.s16,
        right: AppSpacing.s16,
        top: AppSpacing.s16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.s16,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Record reconciliation',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.s12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Statement date'),
              subtitle: Text(DateFormat('d MMM y').format(_date)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: _pickDate,
            ),
            TextField(
              controller: _amount,
              focusNode: _amountFocus,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Bank balance',
                prefixText: 'NPR ',
                errorText:
                    _submitted && validateAmountInput(_amount.text) != null
                    ? validateAmountInput(_amount.text)
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.s8),
            recorded.when(
              loading: () => const Text('Recorded balance: loading...'),
              error: (_, _) => const Text(
                "We couldn't load this report. Check your connection and try again.",
              ),
              data: (value) => Text(
                'Recorded balance on ${DateFormat('d MMM y').format(_date)}: ${value.formatted}\n${parsed == null ? '' : 'Difference: ${Money.paisa(parsed.paisa - value.paisa).formatted}'}',
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            TextField(
              controller: _note,
              focusNode: _noteFocus,
              maxLength: 200,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.s8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s12),
            AppPrimaryButton(
              label: 'Save reconciliation',
              isLoading: inFlight,
              onPressed: inFlight ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateUtils.dateOnly(ref.read(clockProvider)()),
      initialDate: _date,
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  Future<void> _submit() async {
    if (ref.read(recordReconciliationControllerProvider)) return;
    setState(() {
      _submitted = true;
      _error = null;
    });
    final amountError = validateAmountInput(_amount.text);
    if (amountError != null) {
      _amountFocus.requestFocus();
      return;
    }
    final parsed = parseRupeesInput(_amount.text);
    if (parsed == null) {
      _amountFocus.requestFocus();
      return;
    }
    if (_note.text.length > 200) {
      _noteFocus.requestFocus();
      return;
    }
    try {
      await ref
          .read(recordReconciliationControllerProvider.notifier)
          .record(statementDate: _date, bankBalance: parsed, note: _note.text);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reconciliation recorded')),
        );
      }
    } on ReconciliationException catch (error) {
      setState(() {
        _error = switch (error.code) {
          ReconciliationErrorCode.alreadyRecorded =>
            'A reconciliation for this date already exists.',
          ReconciliationErrorCode.invalidInput =>
            'Check the details and try again.',
        };
      });
    } on PermissionDeniedException {
      setState(
        () => _error = "You can't record reconciliations for this group.",
      );
    } on GroupAccessException {
      setState(
        () => _error = "You can't record reconciliations for this group.",
      );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(
        () => _error = "We couldn't save the reconciliation. Please try again.",
      );
    }
  }
}
