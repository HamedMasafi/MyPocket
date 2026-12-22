import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:mypocket/services/dashboard.dart';
import 'package:mypocket/screens/transaction_pickers.dart';

void main() {
  test('month navigation crosses the Jalali year boundary', () {
    final date = Jalali(1405, 1, 15).toDateTime();
    final previous = Jalali.fromDateTime(shiftJalaliMonth(date, -1));
    expect(previous.year, 1404);
    expect(previous.month, 12);
    expect(
        Jalali.fromDateTime(shiftJalaliMonth(previous.toDateTime(), 1)).month,
        1);
  });

  testWidgets('calculator keypad is LTR in RTL layout', (tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(
        home: Directionality(
      textDirection: TextDirection.rtl,
      child: Builder(
          builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await showModalBottomSheet<int>(
                          isScrollControlled: true,
                          context: context,
                          builder: (_) => const AmountCalculator(initial: 0));
                    },
                    child: const Text('open')),
              )),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
        Directionality.of(tester.element(find.text('7'))), TextDirection.ltr);
    for (final key in ['7', '+', '3', '=']) {
      await tester.tap(find.text(key));
      await tester.pump();
    }
    await tester.tap(find.text('استفاده از مبلغ'));
    await tester.pumpAndSettle();
    expect(result, 10);
  });
}
