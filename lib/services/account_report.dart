import 'package:shamsi_date/shamsi_date.dart';
import '../models/entry.dart';

enum AccountReportPeriod { daily, weekly, monthly }

class AccountReportItem {
  final DateTime start;
  final int received, paid;
  const AccountReportItem(this.start, this.received, this.paid);
  int get net => received - paid;
}

class AccountReport {
  final List<AccountReportItem> items;
  const AccountReport(this.items);

  int get receivedTotal => items.fold(0, (total, item) => total + item.received);
  int get paidTotal => items.fold(0, (total, item) => total + item.paid);

  factory AccountReport.forRange(Iterable<Entry> entries, String accountId,
      DateTime start, DateTime end, AccountReportPeriod period) {
    final firstDay = DateTime(start.year, start.month, start.day);
    final lastDay = DateTime(end.year, end.month, end.day);
    if (end.isBefore(start)) return const AccountReport([]);

    DateTime bucketFor(DateTime date) {
      final day = DateTime(date.year, date.month, date.day);
      return switch (period) {
        AccountReportPeriod.daily => day,
        AccountReportPeriod.weekly =>
          day.subtract(Duration(days: (day.weekday + 1) % 7)),
        AccountReportPeriod.monthly => () {
            final j = Jalali.fromDateTime(day);
            return Jalali(j.year, j.month, 1).toDateTime();
          }(),
      };
    }

    DateTime next(DateTime current) => switch (period) {
          AccountReportPeriod.daily => current.add(const Duration(days: 1)),
          AccountReportPeriod.weekly => current.add(const Duration(days: 7)),
          AccountReportPeriod.monthly => () {
              final j = Jalali.fromDateTime(current);
              return (j.month == 12
                      ? Jalali(j.year + 1, 1, 1)
                      : Jalali(j.year, j.month + 1, 1))
                  .toDateTime();
            }(),
        };

    final totals = <DateTime, List<int>>{};
    for (final entry in entries) {
      if (entry.date.isBefore(start) || entry.date.isAfter(end)) continue;
      final day = DateTime(entry.date.year, entry.date.month, entry.date.day);
      final received = entry.destinationAccountId == accountId;
      final paid = entry.sourceAccountId == accountId;
      if (!received && !paid) continue;
      final bucket = bucketFor(day);
      final amounts = totals.putIfAbsent(bucket, () => [0, 0]);
      if (received) amounts[0] += entry.amountInRial;
      if (paid) amounts[1] += entry.amountInRial;
    }

    final result = <AccountReportItem>[];
    var bucket = bucketFor(firstDay);
    final lastBucket = bucketFor(lastDay);
    while (!bucket.isAfter(lastBucket)) {
      final amounts = totals[bucket] ?? const [0, 0];
      result.add(AccountReportItem(bucket, amounts[0], amounts[1]));
      bucket = next(bucket);
    }
    return AccountReport(result);
  }
}
