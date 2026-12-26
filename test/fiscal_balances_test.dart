import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/models/fiscal_year.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/models/bank_observation.dart';
import 'package:mypocket/data/bank_observation_store.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/family_store.dart';
import 'package:mypocket/data/fiscal_store.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/services/dashboard.dart';
import 'package:mypocket/services/money_input.dart';
import 'package:mypocket/services/backup_service.dart';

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
  const bank = FinanceAccount(
      id: 'b', parentId: 'bank', name: 'بانک', openingBalance: 100);
  final year = FiscalYear(
      id: 'y',
      name: 'سال',
      start: DateTime(2026, 3, 21),
      end: DateTime(2027, 3, 20));
  final entries = [
    Entry(
        id: 'e',
        kind: EntryKind.expense,
        amount: 20,
        category: 'غذا',
        note: '',
        date: DateTime(2026, 6, 1),
        sourceAccountId: 'b',
        destinationAccountId: 'food'),
    Entry(
        id: 'i',
        kind: EntryKind.income,
        amount: 10,
        category: 'حقوق',
        note: '',
        date: DateTime(2026, 7, 1),
        sourceAccountId: 'income',
        destinationAccountId: 'b'),
  ];
  test(
      'derive opening from observed balance without double counting imported entries',
      () {
    final observation = BankObservation(
        id: 'o',
        accountId: 'b',
        at: DateTime(2026, 8, 1),
        balanceRial: 900,
        source: 'sms');
    final opening =
        suggestedOpening(bank, year, entries, [year], [observation]);
    expect(opening, 1000);
    final confirmed = year.confirmOpenings({'b': opening});
    expect(balanceAt(bank, entries, [confirmed], observation.at), 900);
    expect(balanceAt(bank, entries, [confirmed], DateTime(2026, 6, 2)), 800);
  });
  test('opening confirmation is required and survives closing', () {
    expect(year.permits(DateTime(2026, 6, 1), DateTime(2026, 6, 1)), isFalse);
    final confirmed = year.confirmOpenings({'b': 1000});
    expect(
        confirmed.permits(DateTime(2026, 6, 1), DateTime(2026, 6, 1)), isTrue);
    expect(FiscalYear.fromJson(confirmed.close().toJson()).bankOpeningRial['b'],
        1000);
  });
  test('SQLite observations survive backup replacement and restore', () async {
    final o = BankObservation(
        id: 'o',
        accountId: 'b',
        at: DateTime(2026, 8, 1),
        balanceRial: 900,
        source: 'manual');
    await BankObservationStore().upsert(o);
    final backup = await BackupService().export();
    await BackupService().reset();
    expect(await BankObservationStore().load(), isEmpty);
    await BackupService().restore(backup);
    expect((await BankObservationStore().load()).single.balanceRial, 900);
  });
  test('toman input preserves one rial', () {
    expect(parseTomanRial('۱۲٬۳۴۵٫۶'), 123456);
    expect(formatToman(-123456), '-12345.6');
  });
}
