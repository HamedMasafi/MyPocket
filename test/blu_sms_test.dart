import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/services/sms_patterns.dart';

void main() {
  test('Blu withdrawal extracts message date and time', () {
    final bank = jsonDecode(File('assets/sms_patterns/blu.json')
        .readAsStringSync()) as Map<String, dynamic>;
    final patterns = SmsPatterns([bank]);
    final matches = patterns.parse(
      r'بلو\برداشت پول\کاربر عزیز، 2,000,000ریال از حساب شما پرید.\موجودی: 280,447 ریال\۷:۱۳\۱۴۰۵.۰۸.۱۱',
    );
    final match = matches.single;
    expect(match.bankId, 'blu');
    expect(match.kind, 'expense');
    expect(match.amount, 2000000);
    expect(match.unit, 'rial');
    expect(match.balance, '280,447');
    expect(match.date, '1405.08.11');
    expect(match.time, '7:13');
    expect(match.transactionDate, isNotNull);
    expect(match.transactionDate!.hour, 7);
    expect(match.transactionDate!.minute, 13);
  });

  test('invalid date or time requires review', () {
    expect(parseSmsJalali('1405.08.11', '25:13'), isNull);
    expect(parseSmsJalali('1405.15.11', '7:13'), isNull);
  });
}
