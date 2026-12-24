import '../services/pocket_theme.dart';
import 'package:material_ui/material_ui.dart';
import '../services/sms_patterns.dart';

class SmsReviewScreen extends StatefulWidget {
  const SmsReviewScreen({super.key});
  @override
  State<SmsReviewScreen> createState() => _SmsReviewScreenState();
}

class _SmsReviewScreenState extends State<SmsReviewScreen> {
  final text = TextEditingController();
  SmsPatterns? patterns;
  String? bank;
  List<SmsMatch> matches = [];
  String? error;

  @override
  void initState() {
    super.initState();
    SmsPatterns.load().then((value) {
      if (mounted) setState(() => patterns = value);
    }).catchError((Object _) {
      if (mounted) setState(() => error = 'خواندن الگوها ناموفق بود.');
    });
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void parse() {
    try {
      final result = patterns!
          .parse(text.text, bankHint: bank, referenceDate: DateTime.now());
      setState(() {
        matches = result;
        error = result.isEmpty
            ? 'الگویی پیدا نشد. بانک را انتخاب کنید یا متن را بررسی کنید.'
            : null;
      });
    } catch (_) {
      setState(() {
        matches = [];
        error = 'الگوی پیامک قابل خواندن نیست.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('بررسی پیامک بانکی')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const PocketPageBanner(
            title: 'بررسی متن پیامک',
            subtitle: 'متن پیامک را برای شناسایی تراکنش وارد کنید.',
            icon: Icons.sms_rounded,
          ),
          const Text(
              'متن پیامک را وارد کنید. برای قالب‌های مشابه بانک را انتخاب کنید.'),
          if (patterns != null)
            DropdownButton<String>(
              value: bank,
              hint: const Text('تشخیص خودکار بانک'),
              isExpanded: true,
              items: [
                const DropdownMenuItem(
                    value: null, child: Text('تشخیص خودکار بانک')),
                for (final b in patterns!.banks)
                  DropdownMenuItem(
                      value: b['bankId'] as String,
                      child: Text(b['bankName'] as String)),
              ],
              onChanged: (v) => setState(() {
                bank = v;
                matches = [];
              }),
            ),
          TextField(
              controller: text,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'متن پیامک'),
              onChanged: (_) {
                if (matches.isNotEmpty) setState(() => matches = []);
              }),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: patterns == null ? null : parse,
              child: const Text('استخراج اطلاعات')),
          if (error != null) Text(error!),
          for (final m in matches)
            Card(
                child: ListTile(
              title: Text((m.kind == 'income' ? 'دریافت ' : 'پرداخت ') +
                  m.amount.toString() +
                  (m.unit == 'rial' ? ' ریال' : ' تومان')),
              subtitle: Text('تاریخ: ' +
                  (m.date ?? 'نامشخص') +
                  '  ساعت: ' +
                  (m.time ?? 'نامشخص')),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () => Navigator.pop(context, m),
            )),
          const Text(
              'سال تاریخ‌های کوتاه با سال جاری پیشنهاد می‌شود. پیش از ثبت، تاریخ را بررسی کنید.'),
        ]),
      );
}
