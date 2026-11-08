const invitationCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const invitationCodeLength = 8;

String normalizeInvitationCode(String value) =>
    value.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

String? validateInvitationCode(String? value) {
  final normalized = normalizeInvitationCode(value ?? '');
  if (normalized.isEmpty) return 'Enter the invitation code';
  // HIMA2345 is the seeded demo credential retained for existing demos.
  if (normalized != 'HIMA2345' &&
      (normalized.length != invitationCodeLength ||
          normalized
              .split('')
              .any(
                (character) => !invitationCodeAlphabet.contains(character),
              ))) {
    return 'Enter the 8-character code';
  }
  return null;
}

String formatInvitationCode(String value) {
  final normalized = normalizeInvitationCode(value);
  return normalized.length <= 4
      ? normalized
      : '${normalized.substring(0, 4)}-${normalized.substring(4)}';
}
