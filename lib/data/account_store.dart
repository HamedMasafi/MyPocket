import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/finance_account.dart';

class AccountStore {
  static const key = 'finance_accounts_v1';
  static const treeKey = 'finance_accounts_tree_v2';

  Future<List<FinanceAccount>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final tree = prefs.getString(treeKey);
    if (tree != null) {
      return (jsonDecode(tree) as List).map((item) =>
        FinanceAccount.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    }
    final result = [...accountRoots];
    final old = prefs.getString(key);
    if (old != null) {
      for (final item in jsonDecode(old) as List) {
        final map = Map<String, dynamic>.from(item as Map);
        final kind = map['kind'] as String?;
        final parent = kind == 'bank' || kind == 'cash' || kind == 'wallet'
            ? kind! : 'wallet';
        result.add(FinanceAccount(
          id: map['id'] as String, parentId: parent,
          name: map['name'] as String,
          openingBalance: map['openingBalance'] as int? ?? 0,
          icon: parent, canPay: true, canReceive: true,
        ));
      }
      await save(result);
    }
    return result;
  }

  Future<void> save(List<FinanceAccount> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(treeKey,
        jsonEncode(accounts.map((account) => account.toJson()).toList()));
    if (!ok) throw StateError('Account save failed');
  }
}
