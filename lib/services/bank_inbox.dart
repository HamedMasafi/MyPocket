import 'dart:io';
import 'package:flutter/services.dart';
import '../data/sms_store.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import 'sms_patterns.dart';
import 'bank_catalog.dart';

class BankMessage {
  final String id, sender, body;
  final DateTime received;
  final SmsMatch match;
  const BankMessage(this.id, this.sender, this.body, this.received, this.match);
  DateTime get date => match.transactionDate ?? received;
  int get rial => match.amount * (match.unit == 'toman' ? 10 : 1);
}

class BankBalanceMessage {
  final String id, bankId;
  final DateTime at;
  final int balanceRial;
  final String? card, accountNumber;
  const BankBalanceMessage(this.id, this.bankId, this.at, this.balanceRial,
      {this.card, this.accountNumber});
}

FinanceAccount? matchBankAccountNumber(
    String? smsNumber, List<FinanceAccount> accounts,
    {String? bankId}) {
  final number =
      normalizeSmsDigits(smsNumber ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (number.length < 4) return null;
  final bankAccounts = accounts.where((account) {
    if (account.parentId != 'bank' || bankId == null) {
      return account.parentId == 'bank';
    }
    final accountBankId = bankIdForSms(account.bankName ?? account.name);
    return accountBankId == null || accountBankId == bankId;
  });
  String digits(String? value) =>
      normalizeSmsDigits(value ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  final exact = bankAccounts
      .where((account) => digits(account.accountNumber) == number)
      .toList();
  if (exact.length == 1) return exact.single;
  if (exact.isNotEmpty) return null;

  final suffix = bankAccounts
      .where((account) => digits(account.accountNumber).endsWith(number))
      .toList();
  return suffix.length == 1 ? suffix.single : null;
}

class BankInbox {
  static const channel = MethodChannel('dev.tooska.mypocket/sms');
  static bool get supported => Platform.isAndroid;
  static SmsPatterns? _patterns;
  static final _cache = <String, SmsMatch?>{};
  Future<bool> permission({bool request = false}) async {
    if (!supported) return false;
    return await channel.invokeMethod<bool>(
            request ? 'requestPermission' : 'hasPermission') ??
        false;
  }

  Future<List<BankMessage>> pending(List<Entry> entries,
      {DateTime? start, DateTime? end}) async {
    _patterns ??= await SmsPatterns.load();
    final messages = await SmsStore().load(
      start: start,
      end: end == null ? null : end.add(const Duration(seconds: 1)),
      status: SmsStatus.pending,
    );
    return classify([
      for (final message in messages)
        {
          'id': message.id,
          'address': message.sender,
          'body': message.body,
          'date': message.received.millisecondsSinceEpoch,
        }
    ], entries, _patterns!);
  }

  /// Counts the pending bank messages that are not linked to any entry: the
  /// same messages [pending] returns for the processing screen. Non-bank
  /// messages stored from the device inbox are not counted.
  Future<({int total, int today})> pendingCounts(List<Entry> entries,
      {DateTime? now}) async {
    final current = now ?? DateTime.now();
    final start = DateTime(current.year, current.month, current.day);
    final end = start.add(const Duration(days: 1));
    final messages = (await pending(entries))
        .where((message) => !message.received.isAfter(current))
        .toList();
    return (
      total: messages.length,
      today: messages
          .where((m) => !m.received.isBefore(start) && m.received.isBefore(end))
          .length,
    );
  }

  Future<bool> importFromDevice(
      {DateTime? start, DateTime? end, bool requestPermission = false}) async {
    if (!supported || !await permission(request: requestPermission)) {
      return false;
    }
    final rows = await channel.invokeListMethod<dynamic>('readInbox', {
          'start': start?.millisecondsSinceEpoch ?? 0,
          'end': end == null
              ? DateTime.now()
                  .add(const Duration(days: 1))
                  .millisecondsSinceEpoch
              : end.add(const Duration(seconds: 1)).millisecondsSinceEpoch,
        }) ??
        [];
    final messages = rows.map((raw) {
      final row = Map<String, dynamic>.from(raw as Map);
      final received = DateTime.fromMillisecondsSinceEpoch(row['date'] as int);
      return StoredSms(
        'android-sms:${row['id']}:${row['date']}',
        row['address'] as String? ?? '',
        row['body'] as String? ?? '',
        received,
      );
    }).toList();
    await SmsStore().save(messages);
    return true;
  }

  Future<List<BankBalanceMessage>> balanceMessages() async {
    _patterns ??= await SmsPatterns.load();
    final patterns = _patterns!;
    final result = <BankBalanceMessage>[];
    for (final message in await SmsStore().load()) {
      final received = message.received;
      final body = message.body;
      if (!body.contains('موجود') && !body.contains('مانده')) continue;
      final sender = message.sender;
      final hint = patterns.senderHint(sender) ??
          smsSenderHint(
              sender, patterns.banks.map((b) => b['bankId'] as String));
      final matches =
          patterns.parse(body, bankHint: hint, referenceDate: received);
      final match = matches.where((m) => m.balanceRial != null).firstOrNull;
      final balance = match == null
          ? patterns.parseBalance(body, bankHint: hint)
          : (match.bankId, match.balanceRial!);
      if (balance == null) continue;
      result.add(BankBalanceMessage(message.id, balance.$1,
          match?.transactionDate ?? received, balance.$2,
          card: match?.card, accountNumber: match?.accountNumber));
    }
    return result;
  }

  static List<BankMessage> classify(
      List<dynamic> rows, List<Entry> entries, SmsPatterns patterns) {
    final processed = entries.map((e) => e.smsId).whereType<String>().toSet();
    final result = <BankMessage>[];
    for (final raw in rows) {
      final row = Map<String, dynamic>.from(raw as Map);
      final received = DateTime.fromMillisecondsSinceEpoch(row['date'] as int);
      final rowId = row['id'] as String;
      final id =
          rowId.startsWith('android-sms:') || rowId.startsWith('parmis-sms:')
              ? rowId
              : 'android-sms:$rowId:${row['date']}';
      if (processed.contains(id)) continue;
      if (!_cache.containsKey(id)) {
        final sender = row['address'] as String? ?? '';
        final hint = patterns.senderHint(sender) ??
            smsSenderHint(
                sender, patterns.banks.map((b) => b['bankId'] as String));
        final matches = patterns.parse(row['body'] as String? ?? '',
            bankHint: hint, referenceDate: received);
        _cache[id] = matches.isEmpty ? null : matches.first;
      }
      final match = _cache[id];
      if (match != null) {
        result.add(BankMessage(id, row['address'] as String? ?? '',
            row['body'] as String? ?? '', received, match));
      }
    }
    return result;
  }
}
