import 'package:shamsi_date/shamsi_date.dart';
import '../models/finance_account.dart';
import '../models/fiscal_year.dart';
import '../models/entry.dart';
import 'dashboard.dart';

DateTime fiscalLastInstant(FiscalYear year) =>
    DateTime(year.end.year, year.end.month, year.end.day + 1)
        .subtract(const Duration(microseconds: 1));

bool validBalanceDate(FiscalYear year, DateTime at, DateTime now) =>
    !at.isBefore(FiscalYear.day(year.start)) &&
    !at.isAfter(fiscalLastInstant(year)) &&
    !at.isAfter(now);

int importOpening(int actualRial, String accountId, FiscalYear year,
        List<Entry> entries, DateTime at) =>
    actualRial -
    accountMovement(accountId, entries,
        from: FiscalYear.day(year.start), through: at);

int provisionalImportBalance(FinanceAccount bank, FiscalYear year,
        List<Entry> entries, List<FiscalYear> years, DateTime at) =>
    suggestedOpening(bank, year, entries, years, const []) +
    accountMovement(bank.id, entries,
        from: FiscalYear.day(year.start), through: at);

// Offer a current period when the backup has no fiscal year covering today.
// Clip its bounds to avoid overlapping imported periods.
FiscalYear? proposeCurrentYear(
    List<FiscalYear> years, DateTime now, String id) {
  final today = FiscalYear.day(now);
  if (years.any((y) =>
      !today.isBefore(FiscalYear.day(y.start)) &&
      !today.isAfter(FiscalYear.day(y.end)))) return null;
  final j = Jalali.fromDateTime(today);
  var start = Jalali(j.year, 1, 1).toDateTime();
  final lastDay =
      Jalali(j.year, 12, Jalali(j.year, 12, 1).monthLength).toDateTime();
  var end = DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 59);
  for (final y in years) {
    final yStart = FiscalYear.day(y.start), yEnd = FiscalYear.day(y.end);
    if (yEnd.isBefore(today)) {
      final next = DateTime(yEnd.year, yEnd.month, yEnd.day + 1);
      if (next.isAfter(start)) start = next;
    } else if (yStart.isAfter(today)) {
      final previous = DateTime(yStart.year, yStart.month, yStart.day - 1);
      if (previous.isBefore(end)) {
        end = DateTime(
            previous.year, previous.month, previous.day, 23, 59, 59);
      }
    }
  }
  return FiscalYear(
      id: id, name: 'سال مالی جاری ${j.year}', start: start, end: end);
}
