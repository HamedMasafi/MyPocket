import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/screens/accounts_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AccountStore.testPath = ':memory:';
  });
  tearDown(AccountStore.closeForTests);

  test('fixed roots and account storage', () async {
    final store = AccountStore();
    final roots = await store.load();
    expect(roots.where((a) => a.isRoot).length, accountRoots.length);
    final child = FinanceAccount(
        id: '1',
        parentId: 'expense',
        name: 'اغذیه',
        openingBalance: 12000,
        icon: 'food',
        canPay: true);
    await store.save([...roots, child]);
    final restored = (await store.load()).last;
    expect(restored.parentId, 'expense');
    expect(restored.canPay, true);
    expect(restored.openingBalance, 12000);
  });
  test('subtree includes grandchildren', () {
    final accounts = [
      ...accountRoots,
      const FinanceAccount(id: '1', parentId: 'expense', name: 'اغذیه'),
      const FinanceAccount(id: '2', parentId: '1', name: 'گوشت')
    ];
    expect(accountSubtree(accounts, '1'), {'1', '2'});
  });
  test('Persian opening balance', () {
    expect(normalizeAmount('۱۲٬۰۰۰'), '12000');
  });
}
