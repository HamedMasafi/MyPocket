import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/finance_account.dart';
import '../services/account_tree.dart';

Future<List<FinanceAccount>> loadDefaultAccounts() async {
  final result = [...accountRoots];
  final paths = <String, String>{
    for (final root in accountRoots) root.id: root.id
  };
  final text = await rootBundle.loadString('assets/default_accounts.txt');
  for (final line in const LineSplitter().convert(text)) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final parts = line.split('|').map((p) => p.trim()).toList();
    if (parts.length < 2 || parts.length > 3 || !paths.containsKey(parts.first))
      continue;
    var path = parts.first;
    var parent = paths[path]!;
    for (final title in parts.skip(1)) {
      if (title.isEmpty) break;
      path += '|' + accountTitleKey(title);
      if (!paths.containsKey(path)) {
        final id = 'default-' + base64Url.encode(utf8.encode(path));
        result.add(FinanceAccount(
            id: id,
            parentId: parent,
            name: title,
            canPay: true,
            canReceive: true));
        paths[path] = id;
      }
      parent = paths[path]!;
    }
  }
  return result;
}
