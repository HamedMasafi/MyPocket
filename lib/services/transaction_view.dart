import '../models/entry.dart';
import '../models/finance_account.dart';
import '../models/fiscal_year.dart';
import 'money_input.dart';

enum TransactionFlow { payment, receipt, transfer }

// The bank sides determine the label shown in the transaction list.
bool isBankAccount(String? id, Map<String, FinanceAccount> accounts) {
  final seen = <String>{};
  var current = id;
  while (current != null && seen.add(current)) {
    if (current == 'bank') return true;
    final account = accounts[current];
    if (account == null) return false;
    if (account.detailsKind == AccountDetailsKind.bank) return true;
    current = account.parentId;
  }
  return false;
}

TransactionFlow transactionFlow(
    Entry entry, Map<String, FinanceAccount> accounts) {
  final sourceBank = isBankAccount(entry.sourceAccountId, accounts);
  final destinationBank = isBankAccount(entry.destinationAccountId, accounts);
  if (sourceBank && destinationBank) return TransactionFlow.transfer;
  if (sourceBank) return TransactionFlow.payment;
  return TransactionFlow.receipt;
}

class TransactionFilters {
  final DateTime? start, end;
  final String? source, destination, member;
  final int? minRial, maxRial;
  const TransactionFilters(
      {this.start,
      this.end,
      this.source,
      this.destination,
      this.member,
      this.minRial,
      this.maxRial});

  bool get active =>
      start != null ||
      end != null ||
      source != null ||
      destination != null ||
      member != null ||
      minRial != null ||
      maxRial != null;

  bool matches(Entry e) {
    final day = FiscalYear.day(e.date);
    return (start == null || !day.isBefore(FiscalYear.day(start!))) &&
        (end == null || !day.isAfter(FiscalYear.day(end!))) &&
        (source == null || e.sourceAccountId == source) &&
        (destination == null || e.destinationAccountId == destination) &&
        (member == null || e.memberIds.contains(member)) &&
        (minRial == null || e.amountInRial >= minRial!) &&
        (maxRial == null || e.amountInRial <= maxRial!);
  }

  TransactionFilters without(String key) => TransactionFilters(
      start: key == 'date' ? null : start,
      end: key == 'date' ? null : end,
      source: key == 'source' ? null : source,
      destination: key == 'destination' ? null : destination,
      member: key == 'member' ? null : member,
      minRial: key == 'amount' ? null : minRial,
      maxRial: key == 'amount' ? null : maxRial);
}

String persianDigits(String text) {
  const digits = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < digits.length; i++) {
    text = text.replaceAll(i.toString(), digits[i]);
  }
  return text;
}

String displayToman(int rial) {
  final parts = formatToman(rial).split('.');
  final sign = parts.first.startsWith('-') ? '-' : '';
  final whole = parts.first.replaceFirst('-', '');
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write('٬');
    grouped.write(whole[i]);
  }
  return persianDigits(
      '$sign$grouped${parts.length > 1 ? '٫${parts[1]}' : ''}');
}

class TransactionDay {
  final DateTime day;
  final List<Entry> entries;
  const TransactionDay(this.day, this.entries);
}

List<TransactionDay> groupTransactions(Iterable<Entry> entries) {
  final sorted = entries.toList()
    ..sort((a, b) {
      final date = b.date.compareTo(a.date);
      return date != 0 ? date : a.id.compareTo(b.id);
    });
  final groups = <DateTime, List<Entry>>{};
  for (final e in sorted) {
    groups.putIfAbsent(FiscalYear.day(e.date), () => []).add(e);
  }
  return groups.entries.map((g) => TransactionDay(g.key, g.value)).toList();
}
