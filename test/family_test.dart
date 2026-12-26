import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/family_store.dart';
import 'package:mypocket/models/family_member.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FamilyStore.testPath = ':memory:';
  });
  tearDown(FamilyStore.closeForTests);

  test('family members retain stable IDs when renamed', () async {
    final store = FamilyStore();
    expect(await store.load(), isEmpty);
    await store.save([const FamilyMember(id: '1', name: 'سارا')]);
    final member = (await store.load()).single;
    expect(member.id, '1');
    expect(member.name, 'سارا');
    await store.save([FamilyMember(id: member.id, name: 'سارا محمدی')]);
    expect((await store.load()).single.id, '1');
    await store.save([]);
    expect(await store.load(), isEmpty);
  });
}
