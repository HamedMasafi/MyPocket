import '../services/bank_inbox.dart';
import '../services/latest_bank_balances.dart';
import '../services/pocket_theme.dart';
import 'package:flutter/material.dart';
import '../data/account_store.dart';
import '../data/entry_store.dart';
import '../data/fiscal_store.dart';
import '../data/bank_observation_store.dart';
import '../models/finance_account.dart';
import '../models/entry.dart';
import '../models/fiscal_year.dart';
import '../models/bank_observation.dart';
import '../services/dashboard.dart';
import '../services/money_input.dart';
import '../services/persian_calendar.dart';
import '../services/ids.dart';
import 'transaction_pickers.dart';

class BankReconciliationScreen extends StatefulWidget {
  const BankReconciliationScreen({super.key});
  @override
  State<BankReconciliationScreen> createState() =>
      _BankReconciliationScreenState();
}

class _BankReconciliationScreenState extends State<BankReconciliationScreen> {
  List<FinanceAccount> accounts = [];
  List<Entry> entries = [];
  List<FiscalYear> years = [];
  List<BankObservation> observations = [];
  Map<String, BankObservation> latestSms = {};
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final a = await AccountStore().load();
      final e = await EntryStore().load();
      final y = await FiscalStore().load();
      final o = await BankObservationStore().load();
      List<BankBalanceMessage> messages = [];
      if (BankInbox.supported) {
        try {
          final inbox = BankInbox();
          if (await inbox.permission())
            messages = await inbox.balanceMessages();
        } catch (_) {
          // Saved observations remain available when SMS cannot be read.
        }
      }
      final latest = latestBankBalances(a, messages, o);
      if (mounted)
        setState(() {
          accounts = a;
          entries = e;
          years = y;
          observations = o;
          latestSms = latest;
          loading = false;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن مانده‌ها ناموفق بود.';
        });
    }
  }

  Future<void> readSms() async {
    try {
      if (!await BankInbox().permission(request: true)) {
        if (mounted) setState(() => error = 'مجوز خواندن پیامک لازم است.');
        return;
      }
      await load();
    } catch (_) {
      if (mounted) setState(() => error = 'خواندن پیامک‌ها ناموفق بود.');
    }
  }

  Future<void> useSms(BankObservation observation, FinanceAccount bank) async {
    try {
      await BankObservationStore().upsert(observation);
      await load();
      if (mounted) await reconcile(observation, bank);
    } catch (_) {
      if (mounted) setState(() => error = 'ثبت مانده پیامک ناموفق بود.');
    }
  }

  Future<void> addObservation() async {
    final banks = accounts.where((a) => a.parentId == 'bank').toList();
    if (banks.isEmpty) {
      setState(() => error = 'ابتدا حساب بانکی تعریف کنید.');
      return;
    }
    final result = await showDialog<BankObservation>(
        context: context, builder: (_) => ObservationDialog(banks: banks));
    if (result == null || !mounted) return;
    try {
      await BankObservationStore().upsert(result);
      await load();
    } catch (_) {
      if (mounted) setState(() => error = 'ذخیره مانده ناموفق بود.');
    }
  }

  Future<void> reconcile(BankObservation o, FinanceAccount bank) async {
    final calculated = balanceAt(bank, entries, years, o.at);
    final diff = o.balanceRial - calculated;
    if (diff == 0) return;
    if (!await FiscalStore().permits(o.at)) {
      if (mounted)
        setState(() => error =
            'برای ثبت سند اصلاحی، سال مالی این تاریخ باید باز و تأییدشده باشد.');
      return;
    }
    if (!mounted) return;
    final other = await showDialog<String>(
        context: context,
        builder: (_) => AccountPicker(
            accounts: accounts.where((a) => a.id != bank.id).toList(),
            selected: null,
            title: 'حساب مقابل سند اصلاحی'));
    if (other == null || !mounted) return;
    final account = accounts.firstWhere((a) => a.id == other);
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('ثبت سند اصلاحی؟'),
                content: Text(
                    '${formatToman(diff.abs())} تومان · ${diff > 0 ? 'افزایش' : 'کاهش'} مانده ${bank.name} · حساب مقابل: ${account.name}'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('ثبت سند'))
                ]));
    if (ok != true || !mounted) return;
    try {
      final current = await EntryStore().load();
      final freshYears = await FiscalStore().load();
      if (!await FiscalStore().permits(o.at) ||
          balanceAt(bank, current, freshYears, o.at) != calculated) {
        throw StateError('Balance changed');
      }
      final year = await FiscalStore().permittedYear(o.at);
      if (year == null) throw StateError('Year closed');
      final entry = Entry(
          fiscalYearId: year.id,
          id: newId(),
          kind: diff > 0 ? EntryKind.income : EntryKind.expense,
          amount: diff.abs() ~/ 10,
          rialRemainder: diff.abs() % 10,
          category: account.name,
          note: 'سند اصلاحی مانده بانک · ${bank.name}',
          date: o.at,
          sourceAccountId: diff > 0 ? other : bank.id,
          destinationAccountId: diff > 0 ? bank.id : other);
      await EntryStore().save([...current, entry]);
      await load();
    } catch (_) {
      if (mounted)
        setState(() => error = 'مانده تغییر کرده یا ثبت سند ناموفق بود.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('تطبیق مانده بانک')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: addObservation,
          icon: const Icon(Icons.add),
          label: const Text('مانده واقعی')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                  const PocketPageBanner(
                    title: 'تطبیق مانده',
                    subtitle:
                        'مانده واقعی بانک را با گردش ثبت‌شده مقایسه کنید.',
                    icon: Icons.balance_rounded,
                  ),
                  const Text(
                      'پیش از ثبت سند اصلاحی، همه تراکنش‌ها تا زمان مانده را وارد و بررسی کنید.'),
                  if (error != null) Text(error!),
                  const SizedBox(height: 12),
                  const PocketSectionTitle(
                      title: 'آخرین مانده از پیامک', icon: Icons.sms_rounded),
                  if (BankInbox.supported)
                    TextButton.icon(
                        onPressed: readSms,
                        icon: const Icon(Icons.refresh),
                        label: const Text('خواندن پیامک‌ها')),
                  if (latestSms.isEmpty)
                    const Text('مانده پیامکی قابل انتساب به حساب‌ها پیدا نشد.'),
                  for (final bank
                      in accounts.where((a) => a.parentId == 'bank'))
                    if (latestSms[bank.id] case final observation?)
                      Card(
                          child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(bank.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium),
                                    Text(
                                        'مانده واقعی: ${formatToman(observation.balanceRial)} تومان'),
                                    Text(
                                        '${formatJalali(observation.at)} · ${observation.at.hour.toString().padLeft(2, '0')}:${observation.at.minute.toString().padLeft(2, '0')}'),
                                    Text(
                                        'مانده برنامه در همان زمان: ${formatToman(balanceAt(bank, entries, years, observation.at))} تومان'),
                                    TextButton(
                                        onPressed: () =>
                                            useSms(observation, bank),
                                        child: const Text('ثبت و تطبیق مانده')),
                                  ]))),
                  const SizedBox(height: 12),
                  const PocketSectionTitle(
                      title: 'مانده‌های ثبت‌شده', icon: Icons.history_rounded),
                  if (observations.isEmpty)
                    const Text('هنوز مانده واقعی ثبت نشده است.'),
                  for (final o in observations)
                    if (accounts.any((a) => a.id == o.accountId))
                      Builder(builder: (context) {
                        final bank =
                            accounts.firstWhere((a) => a.id == o.accountId);
                        final calculated =
                            balanceAt(bank, entries, years, o.at);
                        final diff = o.balanceRial - calculated;
                        return Card(
                            child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                          '${bank.name} · ${formatJalali(o.at)} ${o.at.hour.toString().padLeft(2, '0')}:${o.at.minute.toString().padLeft(2, '0')}'),
                                      Text(
                                          'واقعی: ${formatToman(o.balanceRial)} تومان'),
                                      if (o.source.startsWith('merged:'))
                                        const Text(
                                            'مانده تاریخی بایگانی‌شده پس از ترکیب')
                                      else ...[
                                        Text(
                                            'برنامه: ${formatToman(calculated)} تومان'),
                                        Text(
                                            'اختلاف: ${formatToman(diff)} تومان'),
                                        if (diff != 0)
                                          TextButton(
                                              onPressed: () =>
                                                  reconcile(o, bank),
                                              child:
                                                  const Text('ثبت سند اصلاحی')),
                                      ],
                                    ])));
                      }),
                ]));
}

class ObservationDialog extends StatefulWidget {
  final List<FinanceAccount> banks;
  const ObservationDialog({super.key, required this.banks});
  @override
  State<ObservationDialog> createState() => _ObservationDialogState();
}

class _ObservationDialogState extends State<ObservationDialog> {
  late String bank = widget.banks.first.id;
  final amount = TextEditingController();
  DateTime at = DateTime.now();
  String? error;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    final d = await showDialog<DateTime>(
        context: context, builder: (_) => JalaliTumbler(initial: at));
    if (d != null && mounted) setState(() => at = d);
  }

  void submit() {
    final value = parseTomanRial(amount.text);
    if (value == null || at.isAfter(DateTime.now())) {
      setState(() => error = 'مانده و زمان معتبر وارد کنید.');
      return;
    }
    Navigator.pop(
        context,
        BankObservation(
            id: newId(),
            accountId: bank,
            at: at,
            balanceRial: value,
            source: 'manual'));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: const Text('ثبت مانده واقعی'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
                isExpanded: true,
                value: bank,
                items: [
                  for (final b in widget.banks)
                    DropdownMenuItem(value: b.id, child: Text(b.name)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => bank = v);
                }),
            TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                    signed: true, decimal: true),
                decoration: const InputDecoration(labelText: 'مانده به تومان')),
            ListTile(
                title: const Text('زمان مانده'),
                subtitle: Text(
                    '${formatJalali(at)} ${at.hour}:${at.minute.toString().padLeft(2, '0')}'),
                onTap: pick),
            if (error != null) Text(error!),
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('انصراف')),
            FilledButton(onPressed: submit, child: const Text('ذخیره'))
          ]);
}
