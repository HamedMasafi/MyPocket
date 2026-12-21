import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/services/bank_inbox.dart';
import 'package:mypocket/services/sms_patterns.dart';

void main() {
  test('recognizes bank messages and hides registered ones', () {
    const patterns = SmsPatterns([
      {
        'bankId': 'blu',
        'rules': [
          {
            'kind': 'expense',
            'unit': 'rial',
            'pattern': r'بلو.*?(?<amount>[0-9,]+) ریال',
            'datePattern': r'(\d{4}\.\d{2}\.\d{2})',
            'timePattern': r'(\d{1,2}:\d{2})'
          }
        ]
      }
    ]);
    final rows = [
      {
        'id': '1',
        'date': 1700000000000,
        'address': 'bank',
        'body': 'بلو 2,000,000 ریال ۷:۱۳ ۱۴۰۵.۰۸.۱۱'
      },
      {'id': '2', 'date': 1700000000001, 'address': 'friend', 'body': 'سلام'},
    ];
    final found = BankInbox.classify(rows, [], patterns);
    expect(found.length, 1);
    expect(found.first.rial, 2000000);
    expect(found.first.match.transactionDate, isNotNull);
    final entry = Entry(
        id: 'e',
        kind: EntryKind.expense,
        amount: 200000,
        category: '',
        note: '',
        date: found.first.date,
        smsId: found.first.id);
    expect(BankInbox.classify(rows, [Entry.fromJson(entry.toJson())], patterns),
        isEmpty);
  });
}
