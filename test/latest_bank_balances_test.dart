import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:mypocket/models/bank_observation.dart';
import 'package:mypocket/services/bank_inbox.dart';
import 'package:mypocket/services/latest_bank_balances.dart';
import 'package:mypocket/services/sms_patterns.dart';

void main() {
  test('latest balance is assigned only to an unambiguous bank account', () {
    const accounts = [
      FinanceAccount(
          id: 'a',
          parentId: 'bank',
          name: 'ملت',
          bankName: 'ملت',
          cardNumber: '1234567890123456'),
      FinanceAccount(
          id: 'b',
          parentId: 'bank',
          name: 'ملت دوم',
          bankName: 'ملت',
          cardNumber: '1234567890127890'),
    ];
    final messages = [
      BankBalanceMessage('old', 'mellat', DateTime(2026, 1, 1), 100,
          card: '3456'),
      BankBalanceMessage('new', 'mellat', DateTime(2026, 1, 2), 200,
          card: '3456'),
      BankBalanceMessage('ambiguous', 'mellat', DateTime(2026, 1, 3), 999),
    ];
    final result = latestBankBalances(accounts, messages, []);
    expect(result['a']!.balanceRial, 200);
    expect(result.containsKey('b'), isFalse);
  });

  test('account number selects the exact latest bank account', () {
    const accounts = [
      FinanceAccount(
          id: 'a',
          parentId: 'bank',
          name: 'بانک الف',
          bankName: 'ملت',
          accountNumber: '12345678'),
      FinanceAccount(
          id: 'b',
          parentId: 'bank',
          name: 'بانک ب',
          bankName: 'ملت',
          accountNumber: '87654321'),
    ];
    final messages = [
      BankBalanceMessage('old', 'mellat', DateTime(2026, 1, 1), 100,
          accountNumber: '12345678'),
      BankBalanceMessage('new', 'mellat', DateTime(2026, 1, 2), 200,
          accountNumber: '87654321'),
      BankBalanceMessage('old-b', 'mellat', DateTime(2026, 1, 3), 300,
          accountNumber: '12345678'),
    ];
    final result = latestBankBalances(accounts, messages, []);
    expect(result['a']!.balanceRial, 300);
    expect(result['b']!.balanceRial, 200);
  });

  test('latest manual balance is selected per bank only', () {
    const accounts = [
      FinanceAccount(
          id: 'a',
          parentId: 'bank',
          name: 'بانک الف'),
      FinanceAccount(
          id: 'b',
          parentId: 'bank',
          name: 'بانک ب'),
    ];
    final observations = [
      BankObservation(
          id: 'manual-old',
          accountId: 'a',
          at: DateTime(2026, 1, 1),
          balanceRial: 100,
          source: 'manual'),
      BankObservation(
          id: 'manual-new',
          accountId: 'a',
          at: DateTime(2026, 1, 2),
          balanceRial: 200,
          source: 'manual'),
      BankObservation(
          id: 'sms',
          accountId: 'b',
          at: DateTime(2026, 1, 3),
          balanceRial: 300,
          source: 'sms'),
    ];
    final result = latestManualBankBalances(accounts, observations);
    expect(result['a']!.balanceRial, 200);
    expect(result.containsKey('b'), isFalse);
  });

  test('derived bank templates recognize balances and short dates', () {
    final bank =
        jsonDecode(File('assets/sms_patterns/mellat.json').readAsStringSync())
            as Map<String, dynamic>;
    final patterns = SmsPatterns([bank]);
    final match = patterns
        .parse(
            'بانك ملت\nبرداشت از حساب\nمبلغ: ۲,۰۰۰ ريال\nموجودي: ۵,۰۰۰ ريال\n۰۵/۰۸/۱۱ ۷:۱۳',
            referenceDate: DateTime(2026, 11, 2))
        .firstWhere((match) =>
            match.amount == 2000 &&
            match.balanceRial == 5000 &&
            match.transactionDate != null);
    expect(match.amount, 2000);
    expect(match.balanceRial, 5000);
    expect(match.transactionDate, isNotNull);
    expect(patterns.parseBalance('بانک ملت\nمانده حساب: ۱۲۳ تومان')?.$2, 1230);
    expect(patterns.parseBalance('مانده حساب: ۱۲۳ تومان'), isNull);
  });

  test('sender aliases identify the bank by full sender ID', () {
    final bank =
        jsonDecode(File('assets/sms_patterns/pasargad.json').readAsStringSync())
            as Map<String, dynamic>;
    final patterns = SmsPatterns([bank]);
    expect(patterns.senderHint('B.Pasargad'), 'pasargad');
    expect(patterns.senderHint('unknown'), isNull);
  });
}
