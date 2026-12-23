import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/services/account_report.dart';

void main() {
  Entry entry(String id, DateTime date,
          {String? source, String? destination, int amount = 100}) =>
      Entry(
          id: id,
          kind: EntryKind.transfer,
          amount: amount,
          category: '',
          note: '',
          date: date,
          sourceAccountId: source,
          destinationAccountId: destination);

  test('daily report groups account receipts and payments by day', () {
    final report = AccountReport.forRange(
        [
          entry('in', DateTime(2026, 12, 1, 23, 59, 59),
              destination: 'bank'),
          entry('out', DateTime(2026, 12, 2), source: 'bank', amount: 25),
          entry('end', DateTime(2026, 12, 2, 23, 59, 59),
              destination: 'bank'),
          entry('other', DateTime(2026, 12, 2), destination: 'cash'),
          entry('outside', DateTime(2026, 12, 3), destination: 'bank'),
        ],
        'bank',
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 2, 23, 59, 59),
        AccountReportPeriod.daily);

    expect(report.items, hasLength(2));
    expect(report.items[0].received, 1000);
    expect(report.items[0].paid, 0);
    expect(report.items[1].received, 1000);
    expect(report.items[1].paid, 250);
    expect(report.items[1].net, -250);
  });

  test('weekly and monthly groups use Saturday weeks and Jalali months', () {
    final entries = [
      entry('a', DateTime(2026, 4, 3), destination: 'bank'),
      entry('b', DateTime(2026, 4, 4), destination: 'bank'),
    ];
    final weekly = AccountReport.forRange(entries, 'bank',
        DateTime(2026, 4, 3), DateTime(2026, 4, 4), AccountReportPeriod.weekly);
    expect(weekly.items, hasLength(2));
    expect(weekly.items.map((item) => item.received), [1000, 1000]);

    final monthly = AccountReport.forRange(
        entries,
        'bank',
        DateTime(2026, 4, 3),
        DateTime(2026, 4, 4),
        AccountReportPeriod.monthly);
    expect(monthly.items, hasLength(1));
    expect(monthly.receivedTotal, 2000);
  });
}
