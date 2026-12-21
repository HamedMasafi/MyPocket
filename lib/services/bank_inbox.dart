import 'dart:io';
import 'package:flutter/services.dart';
import '../models/entry.dart';
import 'sms_patterns.dart';
import 'bank_catalog.dart';
import 'bank_catalog.dart';

class BankMessage {
  final String id, sender;
  final DateTime received;
  final SmsMatch match;
  const BankMessage(this.id, this.sender, this.received, this.match);
  DateTime get date => match.transactionDate ?? received;
  int get rial => match.amount * (match.unit == 'toman' ? 10 : 1);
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
        final hint = smsSenderHint(row['address'] as String? ?? '',
            patterns.banks.map((b) => b['bankId'] as String));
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
