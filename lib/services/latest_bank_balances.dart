import '../models/finance_account.dart';
import '../models/bank_observation.dart';
import 'bank_catalog.dart';
import 'bank_inbox.dart';
import 'sms_patterns.dart';

Map<String, BankObservation> latestManualBankBalances(
    List<FinanceAccount> accounts, List<BankObservation> saved) {
  final bankIds =
      accounts.where((a) => a.parentId == 'bank').map((a) => a.id).toSet();
  final result = <String, BankObservation>{};
  for (final observation in saved) {
    if (observation.source != 'manual' ||
        !bankIds.contains(observation.accountId)) {
      continue;
    }
    final previous = result[observation.accountId];
    if (previous == null || observation.at.isAfter(previous.at)) {
      result[observation.accountId] = observation;
    }
  }
  return result;
}

Map<String, BankObservation> latestBankBalances(List<FinanceAccount> accounts,
    List<BankBalanceMessage> messages, List<BankObservation> saved) {
  final banks = accounts.where((a) => a.parentId == 'bank').toList();
  final result = <String, BankObservation>{};
  for (final o in saved) {
    if ((o.source == 'sms' || o.id.startsWith('sms:')) &&
        !o.source.startsWith('merged:') &&
        banks.any((a) => a.id == o.accountId) &&
        (result[o.accountId] == null ||
            o.at.isAfter(result[o.accountId]!.at))) {
      result[o.accountId] = o;
    }
  }
  String digits(String s) =>
      normalizeSmsDigits(s).replaceAll(RegExp(r'[^0-9]'), '');
  for (final message in messages) {
    final balance = message.balanceRial;
    var candidates = banks
        .where((a) => bankIdForSms(a.bankName ?? a.name) == message.bankId)
        .toList();
    if (message.accountNumber != null) {
      final account = matchBankAccountNumber(
          message.accountNumber, banks, bankId: message.bankId);
      if (account != null) candidates = [account];
      else continue;
    }
    final card = digits(message.card ?? '');
    if (card.length >= 4) {
      final suffix = card.substring(card.length - 4);
      final matches = candidates
          .where((a) => digits(a.cardNumber ?? '').endsWith(suffix))
          .toList();
      if (matches.isNotEmpty)
        candidates = matches;
      else if (candidates.any((a) => (a.cardNumber ?? '').isNotEmpty)) continue;
    }
    if (candidates.length != 1) continue;
    final id = candidates.single.id;
    final observation = BankObservation(
        id: 'sms:${message.id}',
        accountId: id,
        at: message.at,
        balanceRial: balance,
        source: 'sms');
    final previous = result[id];
    if (previous == null || observation.at.isAfter(previous.at))
      result[id] = observation;
  }
  return result;
}
