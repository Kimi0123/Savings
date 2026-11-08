/// Trims, uppercases, and removes whitespace from a payment reference.
String normalizePaymentReference(String value) =>
    value.trim().toUpperCase().replaceAll(' ', '');
