import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/screens/transaction_pickers.dart';
import 'package:mypocket/services/persian_calendar.dart';

void main() {
  test('transaction retains accounts and multiple members', () {
    final entry = Entry(
        id: '1',
        kind: EntryKind.expense,
        amount: 12000,
        category: 'غذا',
        note: '',
        date: DateTime(2026, 12, 20),
        sourceAccountId: 'bank-1',
        destinationAccountId: 'food-1',
        memberIds: ['a', 'b']);
    final restored = Entry.fromJson(entry.toJson());
    expect(restored.sourceAccountId, 'bank-1');
    expect(restored.destinationAccountId, 'food-1');
    expect(restored.memberIds, ['a', 'b']);
  });

  test('older transactions load without members or accounts', () {
    final entry = Entry.fromJson({
      'id': '1',
      'kind': 'income',
      'amount': 10,
      'category': 'حقوق',
      'note': '',
      'date': '2026-12-20T10:00:00'
    });
    expect(entry.memberIds, isEmpty);
    expect(entry.sourceAccountId, isNull);
  });

  testWidgets('calculator returns computed amount', (tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<int>(
                      context: context,
                      builder: (_) => const AmountCalculator(initial: 0));
                },
                child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (final key in ['1', '2', '+', '3', '0', '=']) {
      await tester.tap(find.text(key));
      await tester.pump();
    }
    await tester.tap(find.text('تائید'));
    await tester.pumpAndSettle();
    expect(result, 42);
  });

  testWidgets('Jalali tumbler returns date without time', (tester) async {
    DateTime? result;
    final initial = DateTime(2026, 12, 20, 7, 13);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<DateTime>(
                      context: context,
                      builder: (_) => JalaliTumbler(initial: initial));
                },
                child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('ساعت'), findsNothing);
    expect(find.text('دقیقه'), findsNothing);
    await tester.tap(find.text('تأیید'));
    await tester.pumpAndSettle();
    expect(result, DateTime(2026, 12, 20));
  });

  test('date range helpers set start and end of day', () {
    final date = DateTime(2026, 12, 20, 7, 13, 45);
    expect(startOfDay(date), DateTime(2026, 12, 20));
    expect(endOfDay(date), DateTime(2026, 12, 20, 23, 59, 59));
  });
}
