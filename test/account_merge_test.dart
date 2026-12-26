import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/fiscal_store.dart';
import 'package:mypocket/data/bank_observation_store.dart';
import 'package:mypocket/data/family_store.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/models/fiscal_year.dart';
import 'package:mypocket/models/bank_observation.dart';
import 'package:mypocket/services/account_merge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AccountStore.testPath = ':memory:';
    EntryStore.testPath = ':memory:';
    FiscalStore.testPath = ':memory:';
    FamilyStore.testPath = ':memory:';
    BankObservationStore.testPath = ':memory:';
    SmsStore.testPath = ':memory:';
  });
  tearDown(() async {
    await AccountStore.closeForTests();
    await EntryStore.closeForTests();
    await FiscalStore.closeForTests();
    await FamilyStore.closeForTests();
    await BankObservationStore.closeForTests();
    await SmsStore.closeForTests();
  });

  test('merge moves entries and preserves historical observations and openings',
      () async {
    const source = FinanceAccount(
        id: 'a', parentId: 'bank', name: 'A', openingBalance: 20);
    const destination = FinanceAccount(
        id: 'b', parentId: 'bank', name: 'B', openingBalance: 30);
    await AccountStore().save([...accountRoots, source, destination]);
    final date = DateTime(2026, 1, 5);
    await EntryStore().save([
      Entry(
          id: 'e',
          kind: EntryKind.expense,
          amount: 5,
          category: 'food',
          note: '',
          date: date,
          sourceAccountId: 'a')
    ]);
    await FiscalStore().save([
      FiscalYear(
          id: 'y',
          name: 'year',
          start: DateTime(2026),
          end: DateTime(2026, 12, 31),
          openingsConfirmed: true,
          bankOpeningRial: {'a': 250})
    ]);
    await BankObservationStore().save([
      BankObservation(
          id: 'o', accountId: 'a', at: date, balanceRial: 200, source: 'sms')
    ]);
    expect(await AccountMerge().canDelete({'a'}), isFalse);
    await AccountMerge().merge('a', 'b');
    final accounts = await AccountStore().load();
    expect(accounts.any((a) => a.id == 'a'), isFalse);
    expect(accounts.firstWhere((a) => a.id == 'b').openingBalance, 50);
    expect((await EntryStore().load()).single.sourceAccountId, 'b');
    expect((await FiscalStore().load()).single.bankOpeningRial['b'], 550);
    final observation = (await BankObservationStore().load()).single;
    expect(observation.accountId, 'b');
    expect(observation.source, startsWith('merged:'));
  });

  test('root and non-leaf accounts cannot be removed by merging', () async {
    await AccountStore().save([
      ...accountRoots,
      const FinanceAccount(id: 'a', parentId: 'expense', name: 'A'),
      const FinanceAccount(id: 'b', parentId: 'a', name: 'B')
    ]);
    await expectLater(AccountMerge().merge('a', 'b'), throwsStateError);
    await expectLater(AccountMerge().merge('expense', 'b'), throwsStateError);
  });
}
