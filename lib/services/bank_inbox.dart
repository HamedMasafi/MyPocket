import 'dart:io';
import 'package:flutter/services.dart';
import '../models/entry.dart';
import 'sms_patterns.dart';
import 'bank_catalog.dart';

class BankMessage {
  final String id, sender;
  final DateTime received;
  final SmsMatch match;
  const BankMessage(this.id, this.sender, this.received, this.match);
  DateTime get date => match.transactionDate ?? received;
  int get rial => match.amount * (match.unit == 'toman' ? 10 : 1);
}

class BankBalanceMessage {
  final String id, bankId;
  final DateTime at;
  final int balanceRial;
  final String? card;
  const BankBalanceMessage(this.id, this.bankId, this.at, this.balanceRial,
      {this.card});
}

class BankInbox {
  static const channel = MethodChannel('com.example.mypocket/sms');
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
    if (!await permission()) return [];
    final rows = await channel.invokeListMethod<dynamic>('readInbox', {
          'start': start?.millisecondsSinceEpoch ?? 0,
          'end': end == null
              ? DateTime.now()
                  .add(const Duration(days: 1))
                  .millisecondsSinceEpoch
              : DateTime(end.year, end.month, end.day + 1)
                  .millisecondsSinceEpoch,
        }) ??
        [];
    _patterns ??= await SmsPatterns.load();
    return classify(rows, entries, _patterns!);
  }

  Future<List<BankBalanceMessage>> balanceMessages() async {
    if (!await permission()) return [];
    final rows = await channel.invokeListMethod<dynamic>('readInbox', {
          'start': 0,
          'end': DateTime.now()
              .add(const Duration(days: 1))
              .millisecondsSinceEpoch,
        }) ??
        [];
    _patterns ??= await SmsPatterns.load();
    final patterns = _patterns!;
    final result = <BankBalanceMessage>[];
    for (final raw in rows) {
      final row = Map<String, dynamic>.from(raw as Map);
      final received = DateTime.fromMillisecondsSinceEpoch(row['date'] as int);
      final body = row['body'] as String? ?? '';
      if (!body.contains('موجود') && !body.contains('مانده')) continue;
      final sender = row['address'] as String? ?? '';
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
      result.add(BankBalanceMessage('android-sms:${row['id']}:${row['date']}',
          balance.$1, match?.transactionDate ?? received, balance.$2,
          card: match?.card));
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
      final id = 'android-sms:${row['id']}:${row['date']}';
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
        result.add(
            BankMessage(id, row['address'] as String? ?? '', received, match));
      }
    }
    return result;
  }
}
