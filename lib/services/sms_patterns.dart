import 'dart:convert';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:flutter/services.dart';

class SmsMatch {
  final String bankId;
  final String kind;
  final int amount;
  final String unit;
  final bool unitAssumed;
  final String? balance;
  final int? balanceRial;
  final String? card;
  final String? accountNumber;
  final String? date;
  final String? time;
  final DateTime? transactionDate;

  const SmsMatch(this.bankId, this.kind, this.amount, this.unit,
      {this.unitAssumed = false,
      this.balance,
      this.balanceRial,
      this.card,
      this.accountNumber,
      this.date,
      this.time,
      this.transactionDate});
}

String normalizeSmsDigits(String text) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var result = text;
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  return result;
}

String? _extractAccountNumber(String message) {
  final match = RegExp(
          r'(?:شماره\s*حساب|حساب(?:\s*شماره)?)\s*[:：#-]?\s*([0-9][0-9 \t-]*[0-9]|[0-9]{4,})')
      .firstMatch(message);
  final number = match?.group(1)?.replaceAll(RegExp(r'[^0-9]'), '');
  return number != null && number.length >= 4 ? number : null;
}

class SmsPatterns {
  final List<Map<String, dynamic>> banks;
  const SmsPatterns(this.banks);

  static Future<SmsPatterns> load() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final paths = manifest
        .listAssets()
        .where(
            (p) => p.startsWith('assets/sms_patterns/') && p.endsWith('.json'))
        .toList()
      ..sort();
    final banks = <Map<String, dynamic>>[];
    for (final path in paths) {
      final bank =
          jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>;
      if (bank['bankId'] is! String || bank['rules'] is! List) {
        throw FormatException('Invalid SMS pattern file: $path');
      }
      banks.add(bank);
    }
    return SmsPatterns(banks);
  }

  String? senderHint(String sender) {
    String normalize(String s) => normalizeSmsDigits(s)
        .toLowerCase()
        .replaceAll(RegExp(r'[\s\u200e\u200f\u202a-\u202e]'), '');
    final value = normalize(sender);
    if (value.isEmpty) return null;
    final matches = banks
        .where((bank) => (bank['senderAliases'] as List? ?? const [])
            .whereType<String>()
            .any((alias) => normalize(alias) == value))
        .toList();
    return matches.length == 1 ? matches.single['bankId'] as String : null;
  }

  String? messageHint(String message) {
    String normalize(String s) => normalizeSmsDigits(s)
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll(RegExp(r'[\s\u200e\u200f\u202a-\u202e]+'), ' ')
        .trim();
    final text = normalize(message);
    final matches = banks
        .where((bank) => (bank['messageNames'] as List? ?? const [])
            .whereType<String>()
            .any((name) => text.contains(normalize(name))))
        .toList();
    return matches.length == 1 ? matches.single['bankId'] as String : null;
  }

  // Balance-only notifications need an explicit unit and an unambiguous bank.
  (String, int)? parseBalance(String message, {String? bankHint}) {
    String normalize(String s) =>
        normalizeSmsDigits(s).replaceAll('ي', 'ی').replaceAll('ك', 'ک');
    final text = normalize(message)
        .replaceAll(RegExp(r'[\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '');
    final resolvedHint = bankHint ?? messageHint(text);
    final candidates = banks.where((bank) {
      if (resolvedHint != null) return bank['bankId'] == resolvedHint;
      final name = normalize(bank['bankName'] as String? ?? '');
      if (name.isEmpty) return false;
      return text.contains('بانک $name') || text.contains('$name بانک');
    }).toList();
    if (candidates.length != 1) return null;
    final match = RegExp(
            r'(?:موجودی|مانده(?:\s*حساب)?)\s*[:：]?\s*(-?[0-9,٬]+)\s*(ریال|تومان)')
        .firstMatch(text);
    if (match == null) return null;
    final amount =
        int.tryParse(match.group(1)!.replaceAll(',', '').replaceAll('٬', ''));
    if (amount == null) return null;
    return (
      candidates.single['bankId'] as String,
      amount * (match.group(2) == 'تومان' ? 10 : 1)
    );
  }

  List<SmsMatch> parse(String message,
      {String? bankHint, DateTime? referenceDate}) {
    final normalized = normalizeSmsDigits(message)
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('\\', '\n')
        .replaceAll(RegExp(r'[\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '');
    final matches = <SmsMatch>[];
    final resolvedHint = bankHint ?? messageHint(normalized);
    for (final bank in banks) {
      if (resolvedHint != null &&
          resolvedHint != bank['bankId'] &&
          resolvedHint != bank['bankName']) continue;
      for (final rule in [
        ...bank['rules'] as List,
        ...?bank['generatedRules'] as List?
      ]) {
        if (rule['requiresHint'] == true && resolvedHint == null) continue;
        var kind = rule['kind'];
        var unit = rule['unit'];
        if (unit != 'rial' && unit != 'toman') continue;
        final match = RegExp(rule['pattern'] as String,
                multiLine: rule['multiLine'] == true)
            .firstMatch(normalized);
        if (match == null) continue;
        if (rule['signed'] == true) {
          kind = match.namedGroup('sign') == '+' ? 'income' : 'expense';
        }
        if (kind != 'income' && kind != 'expense') continue;
        String? field(String name) {
          if (!match.groupNames.contains(name)) return null;
          return match.namedGroup(name);
        }

        String? extract(String name) {
          final pattern = rule[name + 'Pattern'];
          if (pattern is! String) return field(name);
          return RegExp(pattern).firstMatch(normalized)?.group(1);
        }

        var date = extract('date');
        if (rule['shortDate'] == true &&
            date != null &&
            referenceDate != null) {
          final year = Jalali.fromDateTime(referenceDate).year;
          date = year.toString() + '/' + date;
        }
        if (date != null &&
            referenceDate != null &&
            RegExp(r'^\d{2}/\d{2}/\d{2}$').hasMatch(date)) {
          final parts = date.split('/');
          final century = Jalali.fromDateTime(referenceDate).year ~/ 100 * 100;
          date = '${century + int.parse(parts[0])}/${parts[1]}/${parts[2]}';
        }
        final time = extract('time');
        final transactionDate = parseSmsJalali(date, time);
        final amount = int.tryParse(
            (field('amount') ?? '').replaceAll(',', '').replaceAll('٬', ''));
        if (amount == null || amount <= 0) continue;
        var unitAssumed = rule['unitAssumed'] == true;
        if (unitAssumed) {
          final rawAmount = field('amount')!;
          final currency = RegExp(RegExp.escape(rawAmount) + r'\s*(ریال|تومان)')
              .firstMatch(normalized)
              ?.group(1);
          if (currency != null) {
            unit = currency == 'تومان' ? 'toman' : 'rial';
            unitAssumed = false;
          }
        }
        final balance = extract('balance');
        final balanceValue = int.tryParse(
            (balance ?? '').replaceAll(',', '').replaceAll('٬', ''));
        final accountNumber =
            extract('account') ?? _extractAccountNumber(normalized);
        matches.add(SmsMatch(
            bank['bankId'] as String, kind as String, amount, unit as String,
            unitAssumed: unitAssumed,
            balance: balance,
            balanceRial: balanceValue == null || unitAssumed
                ? null
                : balanceValue * (unit == 'toman' ? 10 : 1),
            card: extract('card'),
            accountNumber: accountNumber,
            date: date,
            time: time,
            transactionDate: transactionDate));
      }
    }
    return matches;
  }
}

// A missing or invalid date/time stays unconfirmed instead of using receipt time.
DateTime? parseSmsJalali(String? date, String? time) {
  if (date == null || time == null) return null;
  final d = RegExp(r'^(\d{4})[./-](\d{1,2})[./-](\d{1,2})$').firstMatch(date);
  final t = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time);
  if (d == null || t == null) return null;
  final hour = int.parse(t.group(1)!);
  final minute = int.parse(t.group(2)!);
  if (hour > 23 || minute > 59) return null;
  try {
    return Jalali(int.parse(d.group(1)!), int.parse(d.group(2)!),
            int.parse(d.group(3)!), hour, minute)
        .toDateTime();
  } on DateException {
    return null;
  }
}
