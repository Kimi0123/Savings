/// Trims and uppercases a payment reference, removing whitespace and hyphens.
String normalizePaymentReference(String value) =>
    value.trim().toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
