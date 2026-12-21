import 'models/fiscal_year.dart';
import 'dart:async';
import 'services/theme_mode.dart';
import 'services/bank_inbox.dart';
import 'screens/bank_sms_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/account_store.dart';
import 'data/entry_store.dart';
import 'data/fiscal_store.dart';
import 'models/entry.dart';
import 'models/finance_account.dart';
import 'screens/account_avatar.dart';
import 'screens/settings_screen.dart';
import 'screens/transactions_list_screen.dart';
import 'screens/transaction_screen.dart';
import 'services/dashboard.dart';

String formatRial(int rial) {
  final sign = rial < 0 ? '-' : '';
  final n = rial.abs();
  return sign +
      (n ~/ 10).toString() +
      (n % 10 == 0 ? '' : '.' + (n % 10).toString());
}

String digits(String value) {
  const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
  var result = value;
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  return result;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppTheme.load();
  runApp(const MyPocketApp());
}

class MyPocketApp extends StatelessWidget {
  const MyPocketApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.mode,
      builder: (context, mode, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'MyPocket',
            locale: const Locale('fa'),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
                colorScheme:
                    ColorScheme.fromSeed(seedColor: const Color(0xff087f8c)),
                useMaterial3: true,
                fontFamily: 'Vazirmatn'),
            darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                    seedColor: const Color(0xff087f8c),
                    brightness: Brightness.dark),
                useMaterial3: true,
                fontFamily: 'Vazirmatn'),
            themeMode: mode,
            home: const LedgerScreen(),
          ));
}

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen>
    with WidgetsBindingObserver {
  List<Entry> entries = [];
  List<FinanceAccount> accounts = [];
  List<FiscalYear> years = [];
  bool loading = true, weekly = true, busy = false;
  String? error;
  Timer? smsTimer;
  int? pendingSms;
  bool smsPermission = false, checkingSms = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (BankInbox.supported)
      smsTimer =
          Timer.periodic(const Duration(seconds: 60), (_) => refreshSms());
    load();
  }

  @override
  void dispose() {
    smsTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshSms();
  }

  Future<void> refreshSms() async {
    if (!BankInbox.supported || checkingSms) return;
    checkingSms = true;
    try {
      final inbox = BankInbox();
      final allowed = await inbox.permission();
      final pending = allowed
          ? await inbox.pending(await EntryStore().load())
          : <BankMessage>[];
      if (mounted)
        setState(() {
          smsPermission = allowed;
          pendingSms = pending.length;
        });
    } catch (_) {
      if (mounted) setState(() => pendingSms = null);
    } finally {
      checkingSms = false;
    }
  }

  Future<void> load() async {
    try {
      final a = await AccountStore().load();
      final e = await EntryStore().load();
      final y = await FiscalStore().load();
      if (BankInbox.supported) refreshSms();
      if (mounted)
        setState(() {
          accounts = a;
          entries = e;
          years = y;
          loading = false;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن اطلاعات ناموفق بود';
        });
    }
  }

  Future<void> open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await load();
  }

  Future<void> add() async {
    if (!await FiscalStore().permits(DateTime.now())) {
      if (!mounted) return;
      final go = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: const Text('سال مالی باز لازم است'),
                  content: const Text(
                      'برای ثبت تراکنش، سال مالی معتبر را در تنظیمات باز کنید.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('انصراف')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('تنظیمات'))
                  ]));
      if (go == true && mounted) await open(const SettingsScreen());
      return;
    }
    if (!mounted) return;
    final kind = await showModalBottomSheet<EntryKind>(
        context: context,
        builder: (context) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: const Icon(Icons.north_east),
                  title: const Text('پرداخت'),
                  onTap: () => Navigator.pop(context, EntryKind.expense)),
              ListTile(
                  leading: const Icon(Icons.south_west),
                  title: const Text('دریافت'),
                  onTap: () => Navigator.pop(context, EntryKind.income)),
            ])));
    if (!mounted || kind == null) return;
    final entry = await Navigator.of(context).push<Entry>(
        MaterialPageRoute(builder: (_) => TransactionScreen(kind: kind)));
    if (entry == null || !mounted) return;
    setState(() => busy = true);
    try {
      if (!await FiscalStore().permits(entry.date))
        throw StateError('سال مالی بسته است');
      await EntryStore().save([...entries, entry]);
      await load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ثبت تراکنش ناموفق بود.')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = entries.where((e) => sameJalaliMonth(e.date, now));
    int sum(EntryKind kind) => month
        .where((e) => e.kind == kind)
        .fold(0, (a, e) => a + e.amountInRial);
    final groups = expenseGroups(entries, weekly, now).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final names = {for (final a in accounts) a.id: a.name};
    final banks = accounts.where((a) => a.parentId == 'bank').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('کیف پول من'), actions: [
        IconButton(
            tooltip: 'تنظیمات',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => open(const SettingsScreen())),
      ]),
      floatingActionButton: loading || error != null
          ? null
          : FloatingActionButton.extended(
              onPressed: busy ? null : add,
              icon: const Icon(Icons.add),
              label: const Text('ثبت تراکنش')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: TextButton(onPressed: load, child: Text(error!)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                      Card(
                          child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('درآمد و هزینه ماه',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 12),
                                    Text(
                                        'درآمد: ${formatRial(sum(EntryKind.income))} تومان'),
                                    Text(
                                        'هزینه: ${formatRial(sum(EntryKind.expense))} تومان'),
                                  ]))),
                      Card(
                          child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text('هزینه‌ها',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge)),
                                      ChoiceChip(
                                          label: const Text('هفته'),
                                          selected: weekly,
                                          onSelected: (_) =>
                                              setState(() => weekly = true)),
                                      const SizedBox(width: 6),
                                      ChoiceChip(
                                          label: const Text('ماه'),
                                          selected: !weekly,
                                          onSelected: (_) =>
                                              setState(() => weekly = false)),
                                    ]),
                                    if (groups.isEmpty)
                                      const Text(
                                          'هزینه‌ای در این بازه ثبت نشده است.'),
                                    for (final g in groups)
                                      ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(names[g.key] ?? g.key),
                                          trailing: Text(
                                              '${formatRial(g.value)} تومان')),
                                  ]))),
                      Card(
                          child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('بانک‌ها',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    if (banks.isEmpty)
                                      const Text('حساب بانکی تعریف نشده است.'),
                                    for (final bank in banks)
                                      ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: AccountAvatar(account: bank),
                                          title: Text(bank.name),
                                          subtitle: Text(
                                              '${formatRial(balanceAt(bank, entries, years, DateTime.now()))} تومان')),
                                  ]))),
                      if (BankInbox.supported)
                        Card(
                            child: ListTile(
                          leading: const Icon(Icons.sms_outlined),
                          title: const Text('پیامک‌های بانکی ثبت‌نشده'),
                          subtitle: Text(!smsPermission
                              ? 'مجوز خواندن پیامک لازم است'
                              : pendingSms == null
                                  ? 'در حال بررسی'
                                  : '$pendingSms پیامک'),
                          trailing: TextButton(
                              onPressed: () => open(const BankSmsScreen()),
                              child: const Text('پردازش')),
                        )),
                      OutlinedButton.icon(
                          onPressed: () => open(const TransactionsListScreen()),
                          icon: const Icon(Icons.list_alt),
                          label: const Text('تراکنش‌ها و فیلتر پیشرفته')),
                    ]),
    );
  }
}
