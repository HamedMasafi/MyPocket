import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mypocket/main.dart';

void main() {
  testWidgets('empty ledger shows Persian home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyPocketApp());
    await tester.pumpAndSettle();
    expect(find.text('کیف پول من'), findsOneWidget);
    expect(find.text('هنوز تراکنشی ثبت نشده است.'), findsOneWidget);
  });
}
