import 'package:shamsi_date/shamsi_date.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';

DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day)
    .subtract(Duration(days: (d.weekday + 1) % 7));
bool sameJalaliMonth(DateTime a, DateTime b) {
  final x = Jalali.fromDateTime(a), y = Jalali.fromDateTime(b);
  return x.year == y.year && x.month == y.month;
}

Map<String, int> expenseGroups(List<Entry> entries, bool weekly, DateTime now) {
  final start = weekStart(now), end = start.add(const Duration(days: 7));
  final result = <String, int>{};
  for (final e in entries.where((e) => e.kind == EntryKind.expense)) {
    final date = DateTime(e.date.year, e.date.month, e.date.day);
    if (weekly
        ? date.isBefore(start) || !date.isBefore(end)
        : !sameJalaliMonth(date, now)) continue;
    final key = e.destinationAccountId ?? e.category;
    result.update(key, (n) => n + e.amountInRial,
        ifAbsent: () => e.amountInRial);
  }
  return result;
}

int accountBalance(FinanceAccount account, List<Entry> entries) {
  var balance = account.openingBalance * 10;
  for (final e in entries) {
    if (e.sourceAccountId == account.id) balance -= e.amountInRial;
    if (e.destinationAccountId == account.id) balance += e.amountInRial;
  }
  return balance;
}
