import '../services/sync_journal.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/finance_account.dart';
import 'default_accounts.dart';

class AccountStore {
  static const treeKey = 'finance_accounts_tree_v2';

  Future<List<FinanceAccount>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final tree = prefs.getString(treeKey);
    if (tree == null) return loadDefaultAccounts();
    final accounts = (jsonDecode(tree) as List)
        .map((item) =>
            FinanceAccount.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
    if (!accounts.any((account) => account.id == 'asset')) {
      accounts.add(accountRoots.firstWhere((account) => account.id == 'asset'));
    }
    return accounts;
  }

  Future<void> save(List<FinanceAccount> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
        treeKey, jsonEncode(accounts.map((a) => a.toJson()).toList()))) {
      throw StateError('Account save failed');
    }
    await SyncJournal()
        .track('accounts', accounts.map((a) => a.toJson()).toList());
  }
}
