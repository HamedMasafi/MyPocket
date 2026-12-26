import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/screens/transaction_pickers.dart';
import 'package:mypocket/screens/dashboard_view.dart';

void main() {
  testWidgets('filter keeps ancestors and selects only a leaf', (tester) async {
    const accounts = [
      ...accountRoots,
      FinanceAccount(id: 'food', parentId: 'expense', name: 'اغذیه'),
      FinanceAccount(id: 'meat', parentId: 'food', name: 'گوشت'),
      FinanceAccount(id: 'fish', parentId: 'food', name: 'ماهی'),
    ];
    String? selected;
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () async {
                          selected = await showDialog<String>(
                              context: context,
                              builder: (_) => const AccountPicker(
                                  accounts: accounts,
                                  selected: null,
                                  title: 'حساب'));
                        },
                        child: const Text('باز کن')))))));
    await tester.tap(find.text('باز کن'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'گوشت');
    await tester.pumpAndSettle();
    expect(find.text('هزینه'), findsOneWidget);
    expect(find.text('اغذیه'), findsOneWidget);
    expect(find.text('ماهی'), findsNothing);
    await tester
        .tap(find.byWidgetPredicate((w) => w is Text && w.data == 'گوشت'));
    await tester.pumpAndSettle();
    expect(selected, 'meat');
  });

  testWidgets('only one bank expands on a narrow dashboard', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const banks = [
      FinanceAccount(
          id: 'a', parentId: 'bank', name: 'بانک الف', accountNumber: '12345'),
      FinanceAccount(
          id: 'b', parentId: 'bank', name: 'بانک ب', accountNumber: '67890'),
    ];
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
                body: DashboardView(
                    income: 0,
                    expense: 0,
                    groups: const [],
                    names: const {},
                    banks: banks,
                    balances: const {'a': 1234567890, 'b': 987654321},
                    weekly: true,
                    storedSms: 1,
                    storedSmsToday: 1,
                    onPeriodChanged: (_) {},
                    onTransactions: () {},
                    onRefresh: () async {},
                    onSms: () {},
                    onBankAction: (_, __) {})))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('پیامک‌های ثبت‌نشده'));
    expect(find.text('ثبت‌نشده امروز'), findsOneWidget);
    expect(find.text('پردازش پیامک‌ها'), findsOneWidget);
    await tester.ensureVisible(find.text('بانک الف'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'بانک الف'));
    await tester.pumpAndSettle();
    expect(find.text('دریافت'), findsWidgets);
    await tester.ensureVisible(find.text('بانک ب'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'بانک ب'));
    await tester.pumpAndSettle();
    expect(find.text('دریافت'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
