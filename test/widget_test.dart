import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/main.dart';

void main() {
  testWidgets('empty ledger shows Persian home', (tester) async {
    SharedPreferences.setMockInitialValues({
      AccountStore.treeKey:
          jsonEncode(accountRoots.map((a) => a.toJson()).toList()),
      'account_tree_repaired_v3': true,
    });
    await tester.pumpWidget(const MyPocketApp());
    await tester.pumpAndSettle();
    expect(find.text('کیف پول من'), findsOneWidget);
    expect(find.text('درآمد و هزینه ماه'), findsOneWidget);
    expect(find.byTooltip('تنظیمات'), findsOneWidget);
    await tester.tap(find.byTooltip('تنظیمات'));
    await tester.pumpAndSettle();
    expect(find.text('سال‌های مالی'), findsOneWidget);
  });
}
