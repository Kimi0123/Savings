export '../../../shared/models/money_parser.dart'
    show parseRupeesInput, validateAmountInput;

String? validateApprovalTitle(String? value) =>
    _validate(value, 'Title', 2, 60);
String? validateApprovalPayee(String? value) =>
    _validate(value, 'Payee', 2, 60);
String? validateApprovalDescription(String? value) {
  if ((value?.trim().length ?? 0) > 300) return 'Description is too long';
  return null;
}

String? _validate(String? raw, String label, int min, int max) {
  final value = raw?.trim() ?? '';
  if (value.length < min || value.length > max) {
    return '$label must be $min to $max characters';
  }
  return null;
}
