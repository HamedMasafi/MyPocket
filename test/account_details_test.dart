import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/screens/accounts_screen.dart';

void main() {
  test('optional account details round trip', () {
    const bank = FinanceAccount(
        id: '1',
        parentId: 'bank',
        name: 'نمونه',
        detailsKind: AccountDetailsKind.bank,
        bankName: 'بلو',
        accountNumber: '123',
        iban: 'IR123456789012345678901234',
        cardNumber: '1234567890123456',
        cardExpiry: '1408/01',
        cvv2: '123');
    final restored = FinanceAccount.fromJson(bank.toJson());
    expect(restored.bankName, 'بلو');
    expect(restored.accountNumber, '123');
    expect(restored.iban, 'IR123456789012345678901234');
    expect(restored.cardNumber, '1234567890123456');
    expect(restored.cardExpiry, '1408/01');
    expect(restored.cvv2, '123');
    const person = FinanceAccount(
        id: '2',
        parentId: 'wallet',
        name: 'شخص',
        detailsKind: AccountDetailsKind.person,
        firstName: 'سارا',
        lastName: 'احمدی',
        phone: '09120000000');
    final restoredPerson = FinanceAccount.fromJson(person.toJson());
    expect(restoredPerson.firstName, 'سارا');
    expect(restoredPerson.lastName, 'احمدی');
    expect(restoredPerson.phone, '09120000000');
  });

  testWidgets('new account enables pay and receive', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showDialog<FinanceAccount>(
                        context: context,
                        builder: (_) => const AccountDialog(
                            parentId: 'bank',
                            initialKind: AccountDetailsKind.bank)),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final checks =
        tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile));
    expect(checks.length, 2);
    expect(checks.every((c) => c.value == true), isTrue);
    expect(find.text('نام بانک'), findsOneWidget);
    expect(find.text('CVV2'), findsOneWidget);
  });
}
