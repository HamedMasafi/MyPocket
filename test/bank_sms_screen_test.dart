import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/account_store.dart';
import 'package:mypocket/data/bank_observation_store.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/screens/bank_sms_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AccountStore.testPath = ':memory:';
    BankObservationStore.testPath = ':memory:';
    EntryStore.testPath = ':memory:';
    SmsStore.testPath = ':memory:';
  });

  tearDown(() async {
    await AccountStore.closeForTests();
    await BankObservationStore.closeForTests();
    await EntryStore.closeForTests();
    await SmsStore.closeForTests();
  });

  testWidgets('shows stored unprocessed SMS on non-Android platforms',
      (tester) async {
    await SmsStore().save([
      StoredSms('stored-sms', '300087641', 'بلو برداشت پول 2,000 ریال',
          DateTime.now()),
    ]);

    await tester.pumpWidget(const MaterialApp(home: BankSmsScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('بلو برداشت پول 2,000 ریال'), findsOneWidget);
    expect(find.text('شناسایی پیامک‌های دستگاه'), findsNothing);
    expect(find.text('۱ مورد'), findsOneWidget);
    await tester.tap(find.text('۱ مورد'));
    await tester.pumpAndSettle();
    expect(find.textContaining('بلو برداشت پول 2,000 ریال'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
