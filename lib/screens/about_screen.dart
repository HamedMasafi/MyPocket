import '../app_version.dart';
import 'package:material_ui/material_ui.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('درباره ما')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.account_balance_wallet_rounded,
                            size: 48,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(height: 12),
                        Text('کیف پول من',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        const Text(
                            'برنامه حسابداری شخصی و خانوادگی برای ثبت درآمد، هزینه و مدیریت حساب‌ها.'),
                      ]))),
          const Card(
              child: Column(children: [
            ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('نسخه برنامه'),
                subtitle:
                    Text(AppVersion.full, textDirection: TextDirection.ltr)),
            ListTile(
                leading: Icon(Icons.person_outline),
                title: Text('صاحب پروژه'),
                subtitle: Text('حامد مصافی')),
            ListTile(
                leading: Icon(Icons.smart_toy_outlined),
                title: Text('دستیار توسعه'),
                subtitle: Text('Codex، مبتنی بر GPT-6')),
            ListTile(
                leading: Icon(Icons.calendar_today_outlined),
                title: Text('تاریخ این بازبینی'),
                subtitle: Text('۲۲ دسامبر ۲۰۲۶')),
            ListTile(
                leading: Icon(Icons.data_usage),
                title: Text('مصرف توکن'),
                subtitle: Text('آمار دقیق مصرف در این نشست در دسترس نیست.')),
            ListTile(
                leading: Icon(Icons.code),
                title: Text('فناوری'),
                subtitle: Text('Flutter و Dart')),
          ])),
        ]),
      );
}
