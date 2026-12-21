import '../models/entry.dart';
import '../models/fiscal_year.dart';

class IncomeExpenseReport {
  final Map<String, int> income, expense;
  const IncomeExpenseReport(this.income, this.expense);

  int get incomeTotal => income.values.fold(0, (a, b) => a + b);
  int get expenseTotal => expense.values.fold(0, (a, b) => a + b);

  factory IncomeExpenseReport.forRange(
      Iterable<Entry> entries, DateTime start, DateTime end) {
    final income = <String, int>{}, expense = <String, int>{};
    final first = FiscalYear.day(start), last = FiscalYear.day(end);
    for (final entry in entries) {
      final day = FiscalYear.day(entry.date);
      if (day.isBefore(first) || day.isAfter(last)) continue;
      if (entry.kind == EntryKind.transfer) continue;
      final group = entry.kind == EntryKind.income ? income : expense;
      final name =
          entry.category.trim().isEmpty ? 'بدون دسته‌بندی' : entry.category;
      group.update(name, (n) => n + entry.amountInRial,
          ifAbsent: () => entry.amountInRial);
    }
    Map<String, int> sorted(Map<String, int> map) => Map.fromEntries(
        map.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
    return IncomeExpenseReport(sorted(income), sorted(expense));
  }
}
