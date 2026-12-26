import 'bank_sms_screen.dart';
import '../services/bank_inbox.dart';
import '../services/latest_bank_balances.dart';
import '../services/pocket_theme.dart';
import 'package:material_ui/material_ui.dart';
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
  Map<String, BankObservation> latestSms = {};
  Map<String, BankObservation> latestManual = {};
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
      var messages = <BankBalanceMessage>[];
      String? smsError;
      if (BankInbox.supported) {
        try {
          messages = await BankInbox().balanceMessages();
        } catch (_) {
          smsError = 'خواندن پیامک‌های ذخیره‌شده ناموفق بود.';
        }
      }
      final latest = latestBankBalances(a, messages, o);
      final manual = latestManualBankBalances(a, o);
      if (mounted)
        setState(() {
          accounts = a;
          entries = e;
          years = y;
          latestSms = latest;
          latestManual = manual;
          loading = false;
          error = smsError;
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
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const BankSmsScreen()));
    if (mounted) await load();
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

  Future<void> enterRealBalance(FinanceAccount bank) async {
    final result = await showDialog<BankObservation>(
        context: context,
        builder: (_) => ObservationDialog(
            banks: accounts.where((a) => a.parentId == 'bank').toList(),
            initialBankId: bank.id));
    if (result == null || !mounted) return;
    try {
      await BankObservationStore().upsert(result);
      await load();
      final bank = accounts.where((a) => a.id == result.accountId).firstOrNull;
      if (mounted && bank != null) await reconcile(result, bank);
    } catch (_) {
      if (mounted) setState(() => error = 'ثبت مانده واقعی ناموفق بود.');
    }
  }

  Future<void> addObservation() async {
    final banks = accounts.where((a) => a.parentId == 'bank').toList();
    if (banks.isEmpty) {
      setState(() => error = 'ابتدا حساب بانکی تعریف کنید.');
      return;
    }
    final result = await showDialog<BankObservation>(
        context: context,
        builder: (_) =>
            ObservationDialog(banks: banks, initialBankId: banks.first.id));
    if (result == null || !mounted) return;
    try {
      await BankObservationStore().upsert(result);
      await load();
      final bank = accounts.where((a) => a.id == result.accountId).firstOrNull;
      if (mounted && bank != null) await reconcile(result, bank);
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
                      title: 'مانده‌های بانک‌ها',
                      icon: Icons.account_balance_rounded),
                  if (BankInbox.supported)
                    TextButton.icon(
                        onPressed: readSms,
                        icon: const Icon(Icons.sms_rounded),
                        label: const Text('رفتن به صفحه پردازش پیامک‌ها')),
                  for (final bank
                      in accounts.where((a) => a.parentId == 'bank'))
                    Builder(builder: (context) {
                      final sms = latestSms[bank.id];
                      final manual = latestManual[bank.id];
                      BankObservation? real;
                      if (sms != null && manual != null) {
                        real = sms.at.isAfter(manual.at) ? sms : manual;
                      } else {
                        real = sms ?? manual;
                      }
                      final at = real?.at ?? DateTime.now();
                      final realBalance = real?.balanceRial ??
                          balanceAt(bank, entries, years, at);
                      final calculated = balanceAt(bank, entries, years, at);
                      final theme = Theme.of(context);
                      final matches = real != null && realBalance == calculated;
                      final smsSource = real?.source == 'sms' ||
                          real?.id.startsWith('sms:') == true;
                      final cardColor = matches
                          ? theme.colorScheme.primaryContainer
                          : smsSource
                              ? theme.colorScheme.tertiaryContainer
                              : theme.colorScheme.surface;
                      final cardForeground = matches
                          ? theme.colorScheme.onPrimaryContainer
                          : smsSource
                              ? theme.colorScheme.onTertiaryContainer
                              : theme.colorScheme.onSurface;
                      return Card(
                          color: cardColor,
                          child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text(bank.name,
                                              style:
                                                  theme.textTheme.titleMedium)),
                                      Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                              color: real == null
                                                  ? theme.colorScheme
                                                      .surfaceContainerHighest
                                                  : cardForeground
                                                      .withAlpha(20),
                                              borderRadius:
                                                  BorderRadius.circular(20)),
                                          child: Text(
                                              matches
                                                  ? 'تطبیق کامل'
                                                  : smsSource
                                                      ? 'استخراج‌شده از پیامک'
                                                      : real == null
                                                          ? 'مانده برنامه'
                                                          : 'مانده واقعی دستی',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                      color: real == null
                                                          ? theme.colorScheme
                                                              .onSurfaceVariant
                                                          : cardForeground))),
                                    ]),
                                    const SizedBox(height: 8),
                                    Text(
                                        real == null
                                            ? 'مانده واقعی: هنوز استعلام نشده'
                                            : 'مانده واقعی: ${formatToman(realBalance)} تومان',
                                        style: theme.textTheme.titleSmall),
                                    if (real != null)
                                      Text(
                                          '${formatJalali(real.at)} · ${real.at.hour.toString().padLeft(2, '0')}:${real.at.minute.toString().padLeft(2, '0')}'),
                                    Text(
                                        'مانده برنامه در همان زمان: ${formatToman(calculated)} تومان'),
                                    if (sms != null)
                                      TextButton(
                                          onPressed: () => useSms(sms, bank),
                                          child:
                                              const Text('ثبت و تطبیق مانده')),
                                    TextButton(
                                        onPressed: () => enterRealBalance(bank),
                                        child: const Text(
                                            'وارد کردن مانده واقعی')),
                                  ])));
                    }),
                ]));
}

class ObservationDialog extends StatefulWidget {
  final List<FinanceAccount> banks;
  final String initialBankId;
  const ObservationDialog(
      {super.key, required this.banks, required this.initialBankId});
  @override
  State<ObservationDialog> createState() => _ObservationDialogState();
}

class _ObservationDialogState extends State<ObservationDialog> {
  late String bank = widget.initialBankId;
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
    if (d != null && mounted)
      setState(() => at = DateTime(d.year, d.month, d.day, at.hour, at.minute,
          at.second, at.millisecond, at.microsecond));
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
