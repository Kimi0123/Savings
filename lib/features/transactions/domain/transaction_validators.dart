import '../../../../shared/enums/activity_kind.dart';

/// Validates and trims transaction titles.
String? validateTransactionTitle(String? title) {
  final value = title?.trim() ?? '';
  if (value.isEmpty) return 'Enter a title';
  if (value.length < 2 || value.length > 60) {
    return 'Title must be 2 to 60 characters';
  }
  return null;
}

/// Validates optional transaction notes.
String? validateTransactionNote(String? note) {
  if ((note?.trim().length ?? 0) > 200) {
    return 'Keep the note under 200 characters';
  }
  return null;
}

/// Validates a required transaction reversal reason.
String? validateReversalReason(String? reason) {
  final value = reason?.trim() ?? '';
  if (value.isEmpty) return 'Enter a reason';
  if (value.length < 3 || value.length > 200) {
    return 'Reason must be 3 to 200 characters';
  }
  return null;
}

/// Whether [kind] can be recorded directly by a Treasurer.
bool isRecordableKind(ActivityKind kind) =>
    kind == ActivityKind.interest || kind == ActivityKind.expense;
