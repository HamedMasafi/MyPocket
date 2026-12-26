import '../services/pocket_theme.dart';
import '../models/bank_observation.dart';
import '../data/bank_observation_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../services/bank_inbox.dart';
import '../services/bank_catalog.dart';
import '../services/sms_bank_catalog.dart';
import '../services/persian_calendar.dart';
import '../services/transaction_view.dart' show persianDigits;
import '../data/entry_store.dart';
import '../data/sms_store.dart';
import '../data/account_store.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import 'transaction_pickers.dart';
import 'transaction_screen.dart';
import 'sms_review_screen.dart';
import 'registered_sms_screen.dart';

class BankSmsScreen extends StatefulWidget {
  const BankSmsScreen({super.key});
  @override
  State<BankSmsScreen> createState() => _BankSmsScreenState();
}

class _BankSmsScreenState extends State<BankSmsScreen> {
  final inbox = BankInbox();
  DateTime end = DateTime.now();
  DateTime start = DateTime.now();
  List<BankMessage> messages = [];
  Map<String, String> selectedKinds = {};
  final Set<DateTime> collapsed = {};
  bool busy = false, searched = false;
  String? error;

  @override
  void initState() {
    super.initState();
    start = DateTime(1970);
    search(importDevice: false);
  }

  Future<void> identify() async {
    final now = DateTime.now();
    var from = DateTime(now.year, now.month, now.day);
    var until = DateTime(now.year, now.month, now.day, 23, 59, 59);
    void preset(int period) {
      final now = DateTime.now();
      until = DateTime(now.year, now.month, now.day, 23, 59, 59);
      if (period == 30) {
        final j = Jalali.fromDateTime(now);
        final y = j.month == 1 ? j.year - 1 : j.year;
        final m = j.month == 1 ? 12 : j.month - 1;
        final last = Jalali(y, m, 1).monthLength;
        final date = Jalali(y, m, j.day > last ? last : j.day).toDateTime();
        from = DateTime(date.year, date.month, date.day);
      } else {
        final date = now.subtract(Duration(days: period - 1));
        from = DateTime(date.year, date.month, date.day);
      }
    }

    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: const Text('بازه شناسایی پیامک'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Wrap(spacing: 8, children: [
                      for (final p in const [
                        (1, 'امروز'),
                        (3, 'سه روز اخیر'),
                        (7, 'یک هفته اخیر'),
                        (30, 'یک ماه اخیر')
                      ])
                        ActionChip(
                            label: Text(p.$2),
                            onPressed: () => update(() => preset(p.$1))),
                    ]),
                    for (final first in [true, false])
                      ListTile(
                          title: Text(first ? 'تاریخ شروع' : 'تاریخ پایان'),
                          subtitle: Text(formatJalali(first ? from : until)),
                          onTap: () async {
                            final d = await showDialog<DateTime>(
                                context: context,
                                builder: (_) => JalaliTumbler(
                                    initial: first ? from : until));
                            if (d != null && context.mounted)
                              update(() {
                                if (first) {
                                  from = d;
                                } else {
                                  until = DateTime(d.year, d.month, d.day,
                                      d.hour, d.minute, 59);
                                }
                              });
                          }),
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('انصراف')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('شروع شناسایی')),
                  ],
                )));
    if (ok == true && mounted) {
      start = from;
      end = until;
      await search();
    }
  }

  Future<void> search({bool importDevice = true}) async {
    if (start.isAfter(end)) {
      setState(() => error = 'تاریخ شروع باید پیش از پایان باشد.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (importDevice &&
          !await inbox.importFromDevice(
              start: start, end: end, requestPermission: true)) {
        if (mounted)
          setState(() => error =
              'برای خواندن پیامک‌ها مجوز SMS را در تنظیمات برنامه فعال کنید.');
        return;
      }
      final entries = await EntryStore().load();
      final found = await inbox.pending(entries, start: start, end: end);
      // Save observed balances when the bank account is unambiguous.
      final accounts = await AccountStore().load();
      final observations = await BankObservationStore().load();
      final known = observations.map((o) => o.id).toSet();
      final additions = <BankObservation>[];
      for (final message in found) {
        final balance = message.match.balanceRial;
        if (balance == null || known.contains('sms:${message.id}')) continue;
        final banks = accounts
            .where((a) =>
                a.parentId == 'bank' &&
                bankIdForSms(a.bankName ?? a.name) == message.match.bankId)
            .toList();
        final account = matchBankAccountNumber(
                message.match.accountNumber, accounts,
                bankId: message.match.bankId) ??
            (banks.length == 1 ? banks.first : null);
        if (account != null) {
          additions.add(BankObservation(
              id: 'sms:${message.id}',
              accountId: account.id,
              at: message.date,
              balanceRial: balance,
              source: 'sms'));
        }
      }
      if (additions.isNotEmpty)
        await BankObservationStore().save([...observations, ...additions]);
      if (mounted)
        setState(() {
          messages = found;
          selectedKinds = {for (final m in found) m.id: m.match.kind};
          searched = true;
        });
    } catch (_) {
      if (mounted) setState(() => error = 'خواندن پیامک‌ها ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> process(BankMessage message) async {
    final accounts = await AccountStore().load();
    final banks = accounts.where((a) => a.parentId == 'bank').toList();
    final matching = banks
        .where(
            (a) => bankIdForSms(a.bankName ?? a.name) == message.match.bankId)
        .toList();
    if (!mounted) return;
    FinanceAccount? bank = matchBankAccountNumber(
        message.match.accountNumber, accounts,
        bankId: message.match.bankId);
    if (bank == null) {
      var choices = matching.isEmpty ? banks : matching;
      final card = message.match.card;
      if (card != null) {
        final digits = card.replaceAll(RegExp(r'[^0-9۰-۹٠-٩]'), '');
        final suffix =
            digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
        final byCard = choices
            .where((a) => a.cardNumber?.endsWith(suffix) ?? false)
            .toList();
        if (byCard.isNotEmpty) choices = byCard;
      }
      if (choices.isEmpty) {
        setState(() => error = 'ابتدا حساب بانکی را در تنظیمات تعریف کنید.');
        return;
      }
      if (matching.isNotEmpty && choices.length == 1) {
        bank = choices.first;
      } else {
        bank = await showDialog<FinanceAccount>(
            context: context,
            builder: (context) => SimpleDialog(
                    title: const Text('حساب بانکی پیامک را انتخاب کنید'),
                    children: [
                      for (final a in choices)
                        SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, a),
                            child: Text(a.name))
                    ]));
      }
    }
    if (bank == null || !mounted) return;
    if (message.match.unitAssumed) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('بررسی واحد مبلغ'),
                content: const Text(
                    'واحد در قالب مشخص نیست. مبلغ فعلاً ریال فرض شده است. در فرم تراکنش مبلغ را با پیامک تطبیق دهید و در صورت نیاز اصلاح کنید.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('ادامه')),
                ],
              ));
      if (ok != true || !mounted) return;
    }
    if (message.match.balanceRial != null) {
      try {
        await BankObservationStore().upsert(BankObservation(
            id: 'sms:${message.id}',
            accountId: bank.id,
            at: message.date,
            balanceRial: message.match.balanceRial!,
            source: 'sms'));
      } catch (_) {
        if (mounted) setState(() => error = 'ذخیره مانده پیامک ناموفق بود.');
        return;
      }
    }
    if (!mounted) return;
    final result = await Navigator.of(context).push<Entry>(MaterialPageRoute(
        builder: (_) => TransactionScreen(
            kind: (selectedKinds[message.id] ?? message.match.kind) == 'income'
                ? EntryKind.income
                : EntryKind.expense,
            initialRial: message.rial,
            initialDate: message.date,
            bankAccountId: bank!.id,
            smsId: message.id)));
    if (result == null || !mounted) return;
    try {
      final entries = await EntryStore().load();
      if (!entries.any((e) => e.smsId == message.id))
        await EntryStore().save([...entries, result]);
      await SmsStore().setStatus(message.id, SmsStatus.registered);
      if (mounted) await search(importDevice: false);
    } catch (_) {
      if (mounted) setState(() => error = 'ذخیره تراکنش ناموفق بود.');
    }
  }

  Future<void> deleteMessage(BankMessage message) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('حذف پیامک'),
              content: const Text('این پیامک از فهرست برنامه حذف شود؟'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('انصراف')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('حذف')),
              ],
            ));
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await SmsStore().delete(message.id);
      if (mounted) {
        setState(() => messages.removeWhere((item) => item.id == message.id));
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('پیامک حذف شد.')));
      }
    } catch (_) {
      if (mounted) setState(() => error = 'حذف پیامک ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget dayHeader(DateTime day, int count) {
    const weekdays = [
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنجشنبه',
      'جمعه',
      'شنبه',
      'یکشنبه'
    ];
    return InkWell(
        onTap: () => setState(() {
              if (!collapsed.remove(day)) collapsed.add(day);
            }),
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Semantics(
                header: true,
                child: Row(children: [
                  Icon(Icons.calendar_today_outlined,
                      size: 18, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          '${weekdays[day.weekday - 1]}، ${formatJalali(day)}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700))),
                  Icon(collapsed.contains(day)
                      ? Icons.expand_more
                      : Icons.expand_less),
                  Text('${persianDigits(count.toString())} مورد'),
                ]))));
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <DateTime, List<BankMessage>>{};
    for (final message in messages) {
      final day = DateTime(
          message.received.year, message.received.month, message.received.day);
      grouped.putIfAbsent(day, () => []).add(message);
    }
    final groups = grouped.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final days = groups.map((group) => group.key).toSet();
    final allCollapsed = days.isNotEmpty && days.every(collapsed.contains);
    return Scaffold(
        appBar: AppBar(
          title: const Text('پردازش پیامک‌های بانکی'),
          actions: [
            if (groups.isNotEmpty)
              IconButton(
                tooltip: allCollapsed ? 'باز کردن همه' : 'بستن همه',
                icon:
                    Icon(allCollapsed ? Icons.unfold_more : Icons.unfold_less),
                onPressed: () => setState(() {
                  if (allCollapsed) {
                    collapsed.removeAll(days);
                  } else {
                    collapsed.addAll(days);
                  }
                }),
              ),
            IconButton(
              tooltip: 'پیامک‌های ثبت‌شده',
              icon: const Icon(Icons.mark_email_read_outlined),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const RegisteredSmsScreen())),
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const PocketPageBanner(
            title: 'پردازش پیامک‌ها',
            subtitle: 'پیامک‌های ذخیره‌شده را بررسی کنید.',
            // subtitle: BankInbox.supported
            //     ? 'پیامک‌های ذخیره‌شده را بررسی کنید یا پیامک‌های دستگاه را شناسایی کنید.'
            //     : 'پیامک‌های ذخیره‌شده را بررسی کنید یا متن پیامک را دستی وارد کنید.',
            icon: Icons.sms_rounded,
          ),
          if (BankInbox.supported) ...[
            const Text(
                'پیامک‌های دستگاه فقط پس از زدن «شناسایی» خوانده می‌شوند.'),
            FilledButton.icon(
                onPressed: busy ? null : identify,
                icon: const Icon(Icons.manage_search_rounded),
                label: const Text('شناسایی پیامک‌های دستگاه')),
          ] else
            OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SmsReviewScreen())),
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text('بررسی دستی متن پیامک')),
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (searched && messages.isEmpty)
            const Text('پیامک بانکی ثبت‌نشده‌ای در این بازه نیست.'),
          for (final group in groups) ...[
            dayHeader(group.key, group.value.length),
            if (!collapsed.contains(group.key))
              for (final m in group.value)
                Builder(builder: (context) {
                  final kind = selectedKinds[m.id] ?? m.match.kind;
                  final isIncome = kind == 'income';
                  final color = isIncome ? Colors.green : Colors.red;
                  return Card(
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: color, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          title: Text(
                              '${smsBankNames[m.match.bankId] ?? bankCatalog[m.match.bankId] ?? m.match.bankId} · ${isIncome ? 'واریز' : 'برداشت'}'),
                          subtitle: Text(
                              '${formatJalali(m.date)} ${m.date.hour.toString().padLeft(2, '0')}:${m.date.minute.toString().padLeft(2, '0')} · ${m.rial ~/ 10} تومان'
                              '${m.match.transactionDate == null ? ' · زمان دریافت پیامک' : ''}'),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text('متن پیامک:\n${m.body}'),
                        ),
                        RadioGroup<String>(
                          groupValue: kind,
                          onChanged: (value) => {
                            if (value != null)
                              setState(() => selectedKinds[m.id] = value)
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Radio<String>(
                                value: 'income',
                                activeColor: Colors.green,
                              ),
                              const Text('واریز'),
                              Radio<String>(
                                value: 'expense',
                                activeColor: Colors.red,
                              ),
                              const Text('برداشت'),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: 'حذف پیامک',
                                onPressed: busy ? null : () => deleteMessage(m),
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                              FilledButton.icon(
                                onPressed: busy ? null : () => process(m),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('ثبت'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
          ],
        ]));
  }
}
