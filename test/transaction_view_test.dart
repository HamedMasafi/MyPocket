import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/family_store.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/screens/transaction_card.dart';
import 'package:mypocket/screens/transactions_list_screen.dart';
import 'package:mypocket/services/transaction_view.dart';

const bankA = FinanceAccount(
    id: 'a',
    parentId: 'bank',
    name: 'بانک الف',
    detailsKind: AccountDetailsKind.bank);
const bankB = FinanceAccount(
    id: 'b',
    parentId: 'bank',
    name: 'بانک ب',
    detailsKind: AccountDetailsKind.bank);
const food = FinanceAccount(id: 'food', parentId: 'expense', name: 'غذا');
final accounts = [...accountRoots, bankA, bankB, food];
final byId = {for (final a in accounts) a.id: a};
final payment = Entry(
    id: 'p',
    kind: EntryKind.expense,
    amount: 100,
    category: 'غذا',
    note: '',
    date: DateTime(2026, 12, 21, 10),
    sourceAccountId: 'a',
    destinationAccountId: 'food',
    memberIds: ['m']);
final receipt = Entry(
    id: 'r',
    kind: EntryKind.income,
    amount: 200,
    category: 'حقوق',
    note: '',
    date: DateTime(2026, 12, 20, 10),
    sourceAccountId: 'income',
    destinationAccountId: 'a');
final transfer = Entry(
    id: 't',
    kind: EntryKind.transfer,
    amount: 300,
    category: 'انتقال',
    note: '',
    date: DateTime(2026, 12, 21, 11),
    sourceAccountId: 'a',
    destinationAccountId: 'b');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AccountStore.testPath = ':memory:';
    EntryStore.testPath = ':memory:';
    FamilyStore.testPath = ':memory:';
  });
  tearDown(() async {
    await AccountStore.closeForTests();
    await EntryStore.closeForTests();
    await FamilyStore.closeForTests();
  });

  test('bank sides determine the displayed flow', () {
    expect(transactionFlow(payment, byId), TransactionFlow.payment);
    expect(transactionFlow(receipt, byId), TransactionFlow.receipt);
    expect(transactionFlow(transfer, byId), TransactionFlow.transfer);
    const cash = FinanceAccount(id: 'c', parentId: 'cash', name: 'صندوق');
    final noBank = Entry(
        id: 'n',
        kind: EntryKind.expense,
        amount: 1,
        category: '',
        note: '',
        date: DateTime(2026),
        sourceAccountId: cash.id,
        destinationAccountId: food.id);
    expect(transactionFlow(noBank, {...byId, cash.id: cash}),
        TransactionFlow.receipt);
  });
  test('date grouping and inclusive filters', () {
    final groups = groupTransactions([receipt, payment, transfer]);
    expect(groups.length, 2);
    expect(groups.first.entries.map((e) => e.id), ['t', 'p']);
    final filter = TransactionFilters(
        start: DateTime(2026, 12, 21),
        end: DateTime(2026, 12, 21, 23, 59, 59),
        source: 'a',
        destination: 'food',
        member: 'm',
        minRial: 1000,
        maxRial: 1000);
    expect(filter.matches(payment), isTrue);
    expect(filter.matches(transfer), isFalse);
    expect(
        TransactionFilters(start: DateTime(2026, 12, 21, 10, 1))
            .matches(payment),
        isFalse);
    expect(filter.without('destination').destination, isNull);
    expect(displayToman(123456), '۱۲٬۳۴۵٫۶');
  });

  testWidgets('timeline cards and amount filter work', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await AccountStore().save(accounts);
    await EntryStore().save([payment, receipt, transfer]);
    await tester.pumpWidget(const MaterialApp(home: TransactionsListScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionCard), findsNWidgets(3));
    expect(
        tester
            .widgetList<TransactionCard>(find.byType(TransactionCard))
            .map((c) => c.flow),
        [
          TransactionFlow.transfer,
          TransactionFlow.payment,
          TransactionFlow.receipt
        ]);
    await tester.tap(find.text('فیلتر'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '۱۵۰');
    await tester.ensureVisible(find.text('نمایش نتایج'));
    await tester.tap(find.text('نمایش نتایج'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionCard), findsNWidgets(2));
    expect(find.text('پاک کردن همه'), findsOneWidget);
  });
}
