import '../services/pocket_theme.dart';
import '../models/bank_observation.dart';
import '../data/bank_observation_store.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../services/bank_inbox.dart';
import '../services/bank_catalog.dart';
import '../services/persian_calendar.dart';
import '../data/entry_store.dart';
import '../data/account_store.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import 'transaction_pickers.dart';
import 'transaction_screen.dart';
import 'sms_review_screen.dart';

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
  bool busy = false, searched = false;
  String? error;

  void preset(int period) {
    final now = DateTime.now();
    DateTime from;
    if (period == 30) {
      final j = Jalali.fromDateTime(now);
      final y = j.month == 1 ? j.year - 1 : j.year;
      final m = j.month == 1 ? 12 : j.month - 1;
      final last = Jalali(y, m, 1).monthLength;
      from = Jalali(y, m, j.day > last ? last : j.day).toDateTime();
    } else {
      from = now.subtract(Duration(days: period - 1));
    }
    setState(() {
      start = from;
      end = now;
      searched = false;
      messages = [];
      error = null;
    });
  }

  Future<void> pick(bool first) async {
    final d = await showDialog<DateTime>(
        context: context,
        builder: (_) => JalaliTumbler(initial: first ? start : end));
    if (d != null && mounted)
      setState(() {
        if (first) {
          start = d;
        } else {
          end = d;
        }
        searched = false;
        messages = [];
      });
  }

  Future<void> search({bool request = true}) async {
    if (DateTime(start.year, start.month, start.day)
        .isAfter(DateTime(end.year, end.month, end.day))) {
      setState(() => error = 'تاریخ شروع باید پیش از پایان باشد.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!await inbox.permission(request: request)) {
        if (mounted)
          setState(() => error =
              'برای خواندن پیامک‌ها مجوز SMS را در تنظیمات برنامه فعال کنید.');
        return;
      }
      final entries = await EntryStore().load();
      final found = await inbox.pending(entries,
          start: DateTime(start.year, start.month, start.day), end: end);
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
                bankLogoKey(a.bankName ?? a.name) ==
                    smsCatalogKey(message.match.bankId))
            .toList();
        if (banks.length == 1) {
          additions.add(BankObservation(
              id: 'sms:${message.id}',
              accountId: banks.first.id,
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
        .where((a) =>
            bankLogoKey(a.bankName ?? a.name) ==
            smsCatalogKey(message.match.bankId))
        .toList();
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
    if (!mounted) return;
    if (choices.isEmpty) {
      setState(() => error = 'ابتدا حساب بانکی را در تنظیمات تعریف کنید.');
      return;
    }
    FinanceAccount? bank;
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
    if (bank == null || !mounted) return;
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
            kind: message.match.kind == 'income'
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
      if (mounted) await search(request: false);
    } catch (_) {
      if (mounted) setState(() => error = 'ذخیره تراکنش ناموفق بود.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('پردازش پیامک‌های بانکی')),
      body: !BankInbox.supported
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('خواندن خودکار پیامک در این پلتفرم در دسترس نیست.'),
              TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const SmsReviewScreen())),
                  child: const Text('بررسی دستی متن پیامک')),
            ]))
          : ListView(padding: const EdgeInsets.all(16), children: [
              const PocketPageBanner(
                title: 'پردازش پیامک‌ها',
                subtitle:
                    'بازه زمانی را انتخاب کنید و تراکنش‌های بانکی را بررسی کنید.',
                icon: Icons.sms_rounded,
              ),
              Wrap(spacing: 8, children: [
                for (final p in const [
                  (1, 'امروز'),
                  (3, 'سه روز اخیر'),
                  (7, 'یک هفته اخیر'),
                  (30, 'یک ماه اخیر')
                ])
                  ActionChip(
                      label: Text(p.$2),
                      onPressed: busy ? null : () => preset(p.$1)),
              ]),
              ListTile(
                  title: const Text('تاریخ شروع'),
                  subtitle: Text(formatJalali(start)),
                  onTap: busy ? null : () => pick(true)),
              ListTile(
                  title: const Text('تاریخ پایان'),
                  subtitle: Text(formatJalali(end)),
                  onTap: busy ? null : () => pick(false)),
              FilledButton.icon(
                  onPressed: busy ? null : () => search(),
                  icon: const Icon(Icons.sms),
                  label: const Text('خواندن پیامک‌ها')),
              if (busy) const LinearProgressIndicator(),
              if (error != null) Text(error!),
              if (searched && messages.isEmpty)
                const Text('پیامک بانکی ثبت‌نشده‌ای در این بازه نیست.'),
              for (final m in messages)
                Card(
                    child: ListTile(
                        title: Text(
                            '${bankCatalog[m.match.bankId] ?? m.match.bankId} · ${m.match.kind == 'income' ? 'دریافت' : 'پرداخت'}'),
                        subtitle: Text(
                            '${formatJalali(m.date)} ${m.date.hour.toString().padLeft(2, '0')}:${m.date.minute.toString().padLeft(2, '0')} · ${m.rial ~/ 10} تومان'
                            '${m.match.transactionDate == null ? ' · زمان دریافت پیامک' : ''}'),
                        trailing: const Icon(Icons.edit_outlined),
                        onTap: busy ? null : () => process(m))),
            ]));
}
