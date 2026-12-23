import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/services/income_expense_report.dart';

void main() {
  test('includes both end days, groups categories and excludes transfers', () {
    Entry entry(String id, EntryKind kind, int day, int amount) => Entry(
          id: id,
          kind: kind,
          amount: amount,
          category: 'خوراک',
          note: '',
          date: DateTime(2026, 12, day, 23, 59),
        );
    final report = IncomeExpenseReport.forRange([
      entry('a', EntryKind.income, 1, 100),
      entry('b', EntryKind.expense, 2, 20),
      entry('c', EntryKind.expense, 3, 30),
      entry('d', EntryKind.transfer, 2, 500),
      entry('e', EntryKind.expense, 4, 99),
    ], DateTime(2026, 12, 1), DateTime(2026, 12, 3, 23, 59, 59));
    expect(report.incomeTotal, 1000);
    expect(report.expense, {'خوراک': 500});
  });
}
