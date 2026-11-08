import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/group/domain/invitation_code.dart';

void main() {
  test('normalizes, validates, and formats invitation codes', () {
    expect(normalizeInvitationCode(' hima-2345 '), 'HIMA2345');
    expect(formatInvitationCode('hima2345'), 'HIMA-2345');
    expect(validateInvitationCode(''), 'Enter the invitation code');
    expect(validateInvitationCode('HIMA-2345'), isNull);
    expect(validateInvitationCode('HIMA-2340'), 'Enter the 8-character code');
  });
}
