import 'package:mypocket/data/bank_observation_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/family_store.dart';
import 'package:mypocket/data/fiscal_store.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/models/fiscal_year.dart';
import 'package:mypocket/models/family_member.dart';
import 'package:mypocket/services/backup_service.dart';
import 'package:mypocket/services/parmis_import.dart';
import 'package:mypocket/services/sync_journal.dart';
import 'package:mypocket/services/dashboard.dart';
import 'package:mypocket/services/ids.dart';
import 'package:mypocket/screens/accounts_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AccountStore.testPath = ':memory:';
    EntryStore.testPath = ':memory:';
    FamilyStore.testPath = ':memory:';
    FiscalStore.testPath = ':memory:';
    BankObservationStore.testPath = ':memory:';
    SmsStore.testPath = ':memory:';
  });
  tearDown(() async {
    await AccountStore.closeForTests();
    await EntryStore.closeForTests();
    await FamilyStore.closeForTests();
    await FiscalStore.closeForTests();
    await BankObservationStore.closeForTests();
    await SmsStore.closeForTests();
  });

  test('Parmis import replaces every collection', () async {
    await FamilyStore().save([const FamilyMember(id: 'old', name: 'قدیمی')]);
    await EntryStore().save([
      Entry(
          id: 'old',
          kind: EntryKind.expense,
          amount: 10,
          category: 'قدیمی',
          note: '',
          date: DateTime(2026))
    ]);
    await FiscalStore().save([
      FiscalYear(
          id: 'old', name: 'قدیمی', start: DateTime(2026), end: DateTime(2027))
    ]);
    await ParmisImporter().apply(ParmisPlan(accountRoots, [], [], [], 0,
        smsMessages: [
          StoredSms('parmis-sms:1:1', 'bank', 'text', DateTime(2026))
        ],
        hasSmsTable: true));
    expect(await FamilyStore().load(), isEmpty);
    expect(await EntryStore().load(), isEmpty);
    expect(await FiscalStore().load(), isEmpty);
    expect((await AccountStore().load()).length, accountRoots.length);
    expect((await SmsStore().load()).single.body, 'text');
  });
  test('existing account trees gain the asset root', () async {
    await AccountStore().save(
        accountRoots.where((account) => account.id != 'asset').toList());
    expect((await AccountStore().load()).any((a) => a.id == 'asset'), isTrue);
  });
  test('restore replaces rather than merges', () async {
    final backup = await BackupService().export();
    await FamilyStore().save([const FamilyMember(id: 'old', name: 'قدیمی')]);
    await BackupService().restore(backup);
    expect(await FamilyStore().load(), isEmpty);
  });
  test('fiscal year gates dates and closure', () {
    final y = FiscalYear(
        id: 'y',
        name: 'سال',
        start: DateTime(2026),
        end: DateTime(2027),
        openingsConfirmed: true);
    expect(y.permits(DateTime(2026, 5), DateTime(2026, 5)), isTrue);
    expect(y.permits(DateTime(2026, 5), DateTime(2027)), isFalse);
    expect(y.close().permits(DateTime(2026, 5), DateTime(2026, 5)), isFalse);
    expect(y.permits(DateTime(2025), DateTime(2026, 5)), isFalse);
  });
  test('journal records deletions and resolves newer changes', () async {
    final journal = SyncJournal();
    await journal.track('members', [
      {'id': 'a', 'name': 'A'}
    ]);
    final before = await journal.read();
    await journal.track('members', []);
    final after = await journal.read();
    expect(after['members/a']!['value'], isNull);
    expect(SyncJournal.merge(before, after)['members/a']!['value'], isNull);
  });
  test('expense aggregation and bank balance use rials', () {
    final d = DateTime(2026, 12, 21);
    final entries = [
      for (var i = 0; i < 2; i++)
        Entry(
            id: i.toString(),
            kind: EntryKind.expense,
            amount: 10,
            category: 'غذا',
            note: '',
            date: d,
            sourceAccountId: 'b',
            destinationAccountId: 'c'),
    ];
    expect(expenseGroups(entries, true, d)['c'], 200);
    expect(
        accountBalance(
            const FinanceAccount(
                id: 'b', parentId: 'bank', name: 'بانک', openingBalance: 50),
            entries),
        300);
  });
  test('new identifiers and card formatting', () {
    expect(newId(), isNot(newId()));
    expect(formatCard('۱۲۳۴۵۶۷۸۹۰۱۲۳۴۵۶'), '1234 5678 9012 3456');
  });
}
