import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/models/fiscal_year.dart';
import 'package:mypocket/services/dashboard.dart';
import 'package:mypocket/services/import_balances.dart';
import 'package:mypocket/services/parmis_import.dart';
import 'package:mypocket/screens/import_bank_balances_screen.dart';

void main() {
  test('opening matches the actual balance at the selected time', () {
    final year = FiscalYear(
        id: 'y',
        name: 'سال',
        start: DateTime(2026, 3, 21),
        end: DateTime(2027, 3, 20));
    const bank = FinanceAccount(id: 'b', parentId: 'bank', name: 'بانک');
    final at = DateTime(2026, 8, 1, 12);
    final entries = [
      Entry(
          id: '1',
          kind: EntryKind.expense,
          amount: 20,
          category: 'غذا',
          note: '',
          date: DateTime(2026, 6),
          sourceAccountId: 'b'),
      Entry(
          id: '2',
          kind: EntryKind.income,
          amount: 10,
          category: 'درآمد',
          note: '',
          date: DateTime(2026, 7),
          destinationAccountId: 'b'),
      Entry(
          id: '3',
          kind: EntryKind.income,
          amount: 50,
          category: 'آینده',
          note: '',
          date: DateTime(2026, 9),
          destinationAccountId: 'b'),
    ];
    final opening = importOpening(900, bank.id, year, entries, at);
    expect(opening, 1000);
    final confirmed = year.confirmOpenings({bank.id: opening});
    expect(balanceAt(bank, entries, [confirmed], at), 900);
  });

  test('proposes a non-overlapping current year when the backup is historical',
      () {
    final old = FiscalYear(
        id: 'old',
        name: 'قدیم',
        start: DateTime(2025, 1, 1),
        end: DateTime(2026, 5, 31));
    final now = DateTime(2026, 12, 21);
    final current = proposeCurrentYear([old], now, 'new')!;
    expect(current.start, DateTime(2026, 6, 1));
    expect(validBalanceDate(current, now, now), isTrue);
    expect(proposeCurrentYear([current], now, 'duplicate'), isNull);
  });

  testWidgets('review requires actual balances before returning the import',
      (tester) async {
    final now = DateTime.now();
    final year = FiscalYear(
        id: 'y',
        name: 'سال',
        start: DateTime(now.year, 1, 1),
        end: DateTime(now.year, 12, 31));
    const bank = FinanceAccount(id: 'b', parentId: 'bank', name: 'بانک');
    final plan =
        ParmisPlan([...accountRoots, bank], [], [], [], 0, years: [year]);
    ParmisPlan? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await Navigator.of(context).push<ParmisPlan>(
                          MaterialPageRoute(
                              builder: (_) =>
                                  ImportBankBalancesScreen(plan: plan)));
                    },
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید مانده‌ها و ادامه'));
    await tester.pumpAndSettle();
    expect(find.text('مانده واقعی همه بانک‌ها را به تومان وارد کنید.'),
        findsOneWidget);
    await tester.enterText(find.byType(TextField), '۱۲۳٫۴');
    await tester.tap(find.text('تأیید مانده‌ها و ادامه'));
    await tester.pumpAndSettle();
    expect(result!.years.single.bankOpeningRial['b'], 1234);
    expect(result!.observations.single.balanceRial, 1234);
    expect(result!.years.single.openingsConfirmed, isTrue);
  });
}
