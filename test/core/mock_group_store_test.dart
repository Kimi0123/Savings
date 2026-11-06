import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/core/mock/mock_group_store.dart';
import 'package:broke_travelers/core/mock/mock_ledger_data.dart';

void main() {
  test('nextGroupId is unique and addGroup records owner membership', () {
    final store = MockGroupStore();
    final first = store.nextGroupId();
    final second = store.nextGroupId();
    expect(first, isNot(second));
    final data = MockGroupData(
      id: first,
      name: 'New',
      expectedPaisa: 100,
      dueDay: 1,
      createdAt: DateTime(2026),
      roster: const [],
      entries: const [],
    );
    store.addGroup(data, ownerUserId: 'u-new');
    expect(store.groups[first], same(data));
    expect(store.membershipByUserId['u-new'], first);
  });
}
