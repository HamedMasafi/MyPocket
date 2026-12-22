import 'dashboard.dart';
import '../data/account_store.dart';
import '../data/entry_store.dart';
import '../data/fiscal_store.dart';
import '../data/bank_observation_store.dart';
import '../models/finance_account.dart';
import '../models/entry.dart';
import '../models/fiscal_year.dart';
import '../models/bank_observation.dart';

class AccountMerge {
  static bool referenced(Set<String> ids, List<Entry> entries,
          List<FiscalYear> years, List<BankObservation> observations) =>
      entries.any((e) =>
          ids.contains(e.sourceAccountId) ||
          ids.contains(e.destinationAccountId)) ||
      years.any((y) => y.bankOpeningRial.keys.any(ids.contains)) ||
      observations.any((o) => ids.contains(o.accountId));

  Future<bool> canDelete(Set<String> ids) async => !referenced(
      ids,
      await EntryStore().load(),
      await FiscalStore().load(),
      await BankObservationStore().load());

  Future<void> merge(String source, String destination) async {
    final accounts = await AccountStore().load();
    final entries = await EntryStore().load();
    final years = await FiscalStore().load();
    final observations = await BankObservationStore().load();
    final from = accounts.where((a) => a.id == source).firstOrNull;
    final to = accounts.where((a) => a.id == destination).firstOrNull;
    if (from == null ||
        to == null ||
        source == destination ||
        from.isRoot ||
        (to.isRoot && to.id != 'cash' && to.id != 'wallet') ||
        accounts
            .any((a) => a.parentId == source || a.parentId == destination)) {
      throw StateError('دو حساب نهایی متفاوت انتخاب کنید.');
    }
    final nextEntries = [
      for (final e in entries)
        Entry.fromJson({
          ...e.toJson(),
          'sourceAccountId':
              e.sourceAccountId == source ? destination : e.sourceAccountId,
          'destinationAccountId': e.destinationAccountId == source
              ? destination
              : e.destinationAccountId,
          if (e.category == from.name &&
              (e.sourceAccountId == source || e.destinationAccountId == source))
            'category': to.name,
        })
    ];
    final nextYears = [
      for (final y in years)
        () {
          final balances = {...y.bankOpeningRial};
          final fromAnchor = balances.remove(source);
          final toAnchor = balances[destination];
          if (fromAnchor != null || toAnchor != null) {
            final before = FiscalYear.day(y.start)
                .subtract(const Duration(microseconds: 1));
            balances[destination] =
                (fromAnchor ?? balanceAt(from, entries, years, before)) +
                    (toAnchor ?? balanceAt(to, entries, years, before));
          }
          return FiscalYear.fromJson(
              {...y.toJson(), 'bankOpeningRial': balances});
        }()
    ];
    final nextObservations = [
      for (final o in observations)
        BankObservation.fromJson({
          ...o.toJson(),
          'accountId': o.accountId == source ? destination : o.accountId,
          if ((o.accountId == source || o.accountId == destination) &&
              !o.source.startsWith('merged:'))
            'source': 'merged:${o.accountId}:${o.source}'
        })
    ];
    final nextAccounts = [
      for (final a in accounts)
        if (a.id != source)
          a.id == destination
              ? FinanceAccount.fromJson({
                  ...a.toJson(),
                  'openingBalance': a.openingBalance + from.openingBalance
                })
              : a
    ];
    try {
      await EntryStore().save(nextEntries);
      await FiscalStore().save(nextYears);
      await BankObservationStore().save(nextObservations);
      await AccountStore().save(nextAccounts);
    } catch (_) {
      await AccountStore().save(accounts);
      await EntryStore().save(entries);
      await FiscalStore().save(years);
      await BankObservationStore().save(observations);
      rethrow;
    }
  }
}
