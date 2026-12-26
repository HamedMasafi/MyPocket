import 'package:shamsi_date/shamsi_date.dart';

String formatJalali(DateTime date) {
  final j = Jalali.fromDateTime(date);
  return '${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')}';
}

/// Midnight of [date]'s day; used for the start of a date range.
DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Last second of [date]'s day (23:59:59); used for the end of a date range.
DateTime endOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day, 23, 59, 59);
