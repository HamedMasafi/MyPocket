import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/screens/dashboard_view.dart';
import 'package:mypocket/services/pocket_theme.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('dashboard fits a narrow screen in ${brightness.name} mode',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var weekly = true;
      await tester.pumpWidget(MaterialApp(
        theme: PocketTheme.build(brightness),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                    body: DashboardView(
                      income: 1200000,
                      expense: 400000,
                      groups: const [MapEntry('food', 400000)],
                      names: const {'food': 'خوراک'},
                      banks: const [],
                      balances: const {},
                      weekly: weekly,
                      smsSupported: false,
                      storedSms: 0,
                      onPeriodChanged: (value) =>
                          setState(() => weekly = value),
                      onTransactions: () {},
                      onRefresh: () async {},
                      onSms: null,
                    ),
                  )),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('درآمد و هزینه ماه'), findsOneWidget);
      await tester.ensureVisible(find.text('این ماه'));
      await tester.tap(find.text('این ماه'));
      await tester.pumpAndSettle();
      expect(weekly, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
