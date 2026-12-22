import '../models/fiscal_year.dart';
import '../models/bank_observation.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';

DateTime shiftJalaliMonth(DateTime date, int offset) {
  final j = Jalali.fromDateTime(date);
  final index = j.year * 12 + j.month - 1 + offset;
  return Jalali(index ~/ 12, index % 12 + 1, 1).toDateTime();
}

String jalaliMonthLabel(DateTime date) {
  final j = Jalali.fromDateTime(date);
  const names = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند'
  ];
  const digits = '۰۱۲۳۴۵۶۷۸۹';
  var year = j.year.toString();
  for (var i = 0; i < 10; i++) {
    year = year.replaceAll('$i', digits[i]);
  }
  return '${names[j.month - 1]} $year';
}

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

int accountMovement(String id, List<Entry> entries,
    {DateTime? from, DateTime? through}) {
  var total = 0;
  for (final e in entries) {
    if (from != null && e.date.isBefore(from)) continue;
    if (through != null && e.date.isAfter(through)) continue;
    if (e.sourceAccountId == id) total -= e.amountInRial;
    if (e.destinationAccountId == id) total += e.amountInRial;
  }
  return total;
}

int balanceAt(FinanceAccount account, List<Entry> entries,
    List<FiscalYear> years, DateTime at) {
  final anchors = years
      .where((y) =>
          y.openingsConfirmed &&
          y.bankOpeningRial.containsKey(account.id) &&
          !FiscalYear.day(at).isBefore(FiscalYear.day(y.start)))
      .toList()
    ..sort((a, b) => b.start.compareTo(a.start));
  if (anchors.isEmpty)
    return account.openingBalance * 10 +
        accountMovement(account.id, entries, through: at);
  final y = anchors.first;
  return y.bankOpeningRial[account.id]! +
      accountMovement(account.id, entries,
          from: FiscalYear.day(y.start), through: at);
}

// An observed balance is a proposal only. The user must confirm the opening.
int suggestedOpening(
    FinanceAccount account,
    FiscalYear year,
    List<Entry> entries,
    List<FiscalYear> years,
    List<BankObservation> observations) {
  final start = FiscalYear.day(year.start);
  final candidates = observations
      .where((o) =>
          !o.source.startsWith('merged:') &&
          o.accountId == account.id &&
          !o.at.isBefore(start) &&
          !FiscalYear.day(o.at).isAfter(FiscalYear.day(year.end)))
      .toList()
    ..sort((a, b) => b.at.compareTo(a.at));
  if (candidates.isNotEmpty) {
    final o = candidates.first;
    return o.balanceRial -
        accountMovement(account.id, entries, from: start, through: o.at);
  }
  return balanceAt(
      account,
      entries,
      years.where((y) => y.id != year.id).toList(),
      start.subtract(const Duration(microseconds: 1)));
}
