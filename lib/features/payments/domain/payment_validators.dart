import '../../../shared/enums/payment_method.dart';
import 'payment_reference.dart';

/// Returns a user-facing validation message for a payment reference.
String? validatePaymentReference(PaymentMethod method, String? value) {
  final normalized = value == null ? '' : normalizePaymentReference(value);
  if (method == PaymentMethod.cash && normalized.isEmpty) return null;
  if (normalized.isEmpty) return 'Enter the payment reference';
  if (normalized.length < 4 ||
      normalized.length > 40 ||
      !RegExp(r'^[A-Z0-9_/-]+$').hasMatch(normalized)) {
    return 'Use 4 to 40 letters, numbers, - _ or /';
  }
  return null;
}

/// Returns a user-facing validation message for a payment note.
String? validatePaymentNote(String? value) {
  if (value != null && value.length > 200) {
    return 'Keep the note under 200 characters';
  }
  return null;
}
