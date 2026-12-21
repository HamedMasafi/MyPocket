import '../models/bank_observation.dart';
import '../data/bank_observation_store.dart';
import 'dart:convert';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import '../models/entry.dart';
import '../models/fiscal_year.dart';
import '../data/account_store.dart';
import '../data/family_store.dart';
import '../data/entry_store.dart';
import '../data/fiscal_store.dart';
import '../data/default_accounts.dart';
import 'sync_journal.dart';

class BackupService {
  Future<String> export() async => jsonEncode({
        'format': 'mypocket',
        'version': 3,
        'accounts':
            (await AccountStore().load()).map((a) => a.toJson()).toList(),
        'members': (await FamilyStore().load()).map((a) => a.toJson()).toList(),
        'entries': (await EntryStore().load()).map((a) => a.toJson()).toList(),
        'years': (await FiscalStore().load()).map((a) => a.toJson()).toList(),
        'observations': (await BankObservationStore().load())
            .map((a) => a.toJson())
            .toList(),
      });

  Future<void> restore(String content) async {
    final data = jsonDecode(content) as Map<String, dynamic>;
    if (data['format'] != 'mypocket' || data['version'] != 3) {
      throw const FormatException('قالب پشتیبان معتبر نیست');
    }
    List<Map<String, dynamic>> rows(String key) => (data[key] as List)
        .map((v) => Map<String, dynamic>.from(v as Map))
        .toList();
    final accounts = rows('accounts').map(FinanceAccount.fromJson).toList();
    final members = rows('members').map(FamilyMember.fromJson).toList();
    final entries = rows('entries').map(Entry.fromJson).toList();
    final years = rows('years').map(FiscalYear.fromJson).toList();
    final observations =
        rows('observations').map(BankObservation.fromJson).toList();
    final ids = accounts.map((a) => a.id).toSet();
    if (ids.length != accounts.length ||
        !accountRoots.every((r) => ids.contains(r.id)) ||
        accounts.any((a) => a.parentId != null && !ids.contains(a.parentId))) {
      throw const FormatException('ساختار حساب‌ها معتبر نیست');
    }
    await replace(accounts, members, entries,
        years: years, observations: observations, newDataset: true);
  }

  Future<void> reset() async =>
      replace(await loadDefaultAccounts(), [], [], years: [], newDataset: true);

  Future<void> replace(List<FinanceAccount> accounts,
      List<FamilyMember> members, List<Entry> entries,
      {required List<FiscalYear> years,
      List<BankObservation> observations = const [],
      bool newDataset = false}) async {
    final oldA = await AccountStore().load();
    final oldM = await FamilyStore().load();
    final oldE = await EntryStore().load();
    final oldY = await FiscalStore().load();
    final oldO = await BankObservationStore().load();
    try {
      await AccountStore().save(accounts);
      await FamilyStore().save(members);
      await EntryStore().save(entries);
      await FiscalStore().save(years);
      await BankObservationStore().save(observations);
      if (newDataset) await SyncJournal().newDataset();
    } catch (_) {
      await AccountStore().save(oldA);
      await FamilyStore().save(oldM);
      await EntryStore().save(oldE);
      await FiscalStore().save(oldY);
      await BankObservationStore().save(oldO);
      rethrow;
    }
  }
}
