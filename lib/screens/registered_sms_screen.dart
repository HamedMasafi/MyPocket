import 'package:material_ui/material_ui.dart';
import '../data/entry_store.dart';
import '../data/sms_store.dart';
import '../models/entry.dart';
import '../services/persian_calendar.dart';
import '../services/pocket_theme.dart';

class RegisteredSmsScreen extends StatefulWidget {
  const RegisteredSmsScreen({super.key});

  @override
  State<RegisteredSmsScreen> createState() => _RegisteredSmsScreenState();
}

class _RegisteredSmsScreenState extends State<RegisteredSmsScreen> {
  List<(StoredSms, Entry?)> messages = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final entries = await EntryStore().load();
      final registered = {
        for (final entry in entries)
          if (entry.smsId != null) entry.smsId!: entry
      };
      final stored = await SmsStore().load();
      if (mounted) {
        setState(() {
          messages = [
            for (final sms in stored)
              if (sms.status == SmsStatus.registered ||
                  registered.containsKey(sms.id))
                (sms, registered[sms.id])
          ];
          loading = false;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'خواندن پیامک‌های ثبت‌شده ناموفق بود.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('پیامک‌های ثبت‌شده')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: TextButton(onPressed: load, child: Text(error!)))
                : messages.isEmpty
                    ? const Center(child: Text('پیامک ثبت‌شده‌ای وجود ندارد.'))
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          const PocketPageBanner(
                            title: 'پیامک‌های ثبت‌شده',
                            subtitle:
                                'پیامک‌های واردشده از پارمیس و پیامک‌های تبدیل‌شده به تراکنش در این فهرست هستند.',
                            icon: Icons.sms_rounded,
                          ),
                          for (final (sms, entry) in messages)
                            Card(
                              child: ListTile(
                                leading: Icon(entry == null
                                    ? Icons.sms_rounded
                                    : entry.kind == EntryKind.income
                                        ? Icons.south_west_rounded
                                        : Icons.north_east_rounded),
                                title: Text(entry == null
                                    ? formatJalali(sms.received)
                                    : '${entry.amountInRial ~/ 10} تومان · ${formatJalali(entry.date)}'),
                                subtitle: Text(
                                  [
                                    if (entry == null) 'واردشده از پارمیس',
                                    if (sms.sender.isNotEmpty) sms.sender,
                                    sms.body,
                                  ].join('\n'),
                                  maxLines: 5,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                isThreeLine: true,
                              ),
                            ),
                        ],
                      ),
      );
}
