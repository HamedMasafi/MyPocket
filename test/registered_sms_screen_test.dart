import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/entry_store.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/screens/registered_sms_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    EntryStore.testPath = ':memory:';
    SmsStore.testPath = ':memory:';
  });
  tearDown(() async {
    await EntryStore.closeForTests();
    await SmsStore.closeForTests();
  });

  testWidgets('shows SMS imported from Parmis as registered', (tester) async {
    await SmsStore().save([
      StoredSms('parmis-sms:7:1', 'بانک نمونه', 'واریز ۱۰۰۰ ریال',
          DateTime(2026, 1, 2),
          status: SmsStatus.registered),
    ]);

    await tester.pumpWidget(const MaterialApp(home: RegisteredSmsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('واردشده از پارمیس'), findsOneWidget);
    expect(find.text('واریز ۱۰۰۰ ریال'), findsOneWidget);
  });

  testWidgets('does not show unregistered Parmis SMS as registered',
      (tester) async {
    await SmsStore().save([
      StoredSms('parmis-sms:8:2', 'بانک نمونه', 'واریز ۲۰۰۰ ریال',
          DateTime(2026, 1, 2)),
    ]);

    await tester.pumpWidget(const MaterialApp(home: RegisteredSmsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('پیامک ثبت‌شده‌ای وجود ندارد.'), findsOneWidget);
    expect(find.text('واریز ۲۰۰۰ ریال'), findsNothing);
  });
}
