import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/fiscal_store.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/models/finance_account.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'account_tree_repaired_v3': true,
    });
    AccountStore.testPath = ':memory:';
    EntryStore.testPath = ':memory:';
    FiscalStore.testPath = ':memory:';
    SmsStore.testPath = ':memory:';
  });
  tearDown(() async {
    await AccountStore.closeForTests();
    await EntryStore.closeForTests();
    await FiscalStore.closeForTests();
    await SmsStore.closeForTests();
  });

  testWidgets('empty ledger shows Persian home', (tester) async {
    await AccountStore().save(accountRoots);
    await tester.pumpWidget(const MyPocketApp());
    await tester.pumpAndSettle();
    expect(find.text('کیف پول من'), findsWidgets);
    expect(find.text('درآمد و هزینه ماه'), findsOneWidget);
    expect(find.text('تنظیمات'), findsOneWidget);
    await tester.tap(find.text('تنظیمات'));
    await tester.pumpAndSettle();
    expect(find.text('سال‌های مالی'), findsOneWidget);
  });
}
