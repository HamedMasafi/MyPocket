import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/screens/registered_sms_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SmsStore.testPath = ':memory:';
  });

  tearDown(() async {
    await SmsStore.closeForTests();
  });

  testWidgets('shows SMS imported from Parmis as registered', (tester) async {
    await SmsStore().save([
      StoredSms('parmis-sms:7:1', 'بانک نمونه', 'واریز ۱۰۰۰ ریال',
          DateTime(2026, 1, 2)),
    ]);

    await tester.pumpWidget(
        const MaterialApp(home: RegisteredSmsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('واردشده از پارمیس'), findsOneWidget);
    expect(find.text('واریز ۱۰۰۰ ریال'), findsOneWidget);
  });
}
