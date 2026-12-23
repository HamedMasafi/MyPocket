import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/models/finance_account.dart';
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
    expect(found.first.body, 'بلو 2,000,000 ریال ۷:۱۳ ۱۴۰۵.۰۸.۱۱');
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

    final imported = BankInbox.classify([
      {
        'id': 'parmis-sms:7:1700000000000',
        'date': 1700000000000,
        'address': 'bank',
        'body': 'بلو 2,000,000 ریال ۷:۱۳ ۱۴۰۵.۰۸.۱۱'
      }
    ], [], patterns);
    expect(imported.single.id, 'parmis-sms:7:1700000000000');
  });

  test('extracts account numbers from SMS text for account matching', () {
    const patterns = SmsPatterns([
      {
        'bankId': 'mellat',
        'rules': [
          {
            'kind': 'expense',
            'unit': 'rial',
            'pattern': r'برداشت.*?(?<amount>[0-9,]+)',
          }
        ]
      }
    ]);
    final match = patterns
        .parse('برداشت ۱,۰۰۰ ریال\nشماره حساب: ۱۲۳۴ ۵۶۷۸')
        .single;
    expect(match.accountNumber, '12345678');

    const accounts = [
      FinanceAccount(
          id: 'mellat-1',
          parentId: 'bank',
          name: 'ملت اول',
          bankName: 'ملت',
          accountNumber: '12345678'),
      FinanceAccount(
          id: 'mellat-2',
          parentId: 'bank',
          name: 'ملت دوم',
          bankName: 'ملت',
          accountNumber: '87654321'),
    ];
    expect(matchBankAccountNumber(match.accountNumber, accounts)?.id,
        'mellat-1');
    expect(
        matchBankAccountNumber(match.accountNumber, accounts, bankId: 'blu'),
        isNull);
    expect(
        matchBankAccountNumber(match.accountNumber, accounts, bankId: 'mellat')
            ?.id,
        'mellat-1');
  });

  test('matches a unique account suffix but rejects ambiguous matches', () {
    const accounts = [
      FinanceAccount(
          id: 'first',
          parentId: 'bank',
          name: 'اول',
          accountNumber: '12345678'),
      FinanceAccount(
          id: 'second',
          parentId: 'bank',
          name: 'دوم',
          accountNumber: '87655678'),
    ];
    expect(matchBankAccountNumber('5678', accounts), isNull);
    expect(matchBankAccountNumber('5678', [accounts.first])?.id, 'first');
    expect(matchBankAccountNumber('7654', accounts), isNull);
  });
}
