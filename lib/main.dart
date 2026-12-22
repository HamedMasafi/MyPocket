import 'models/fiscal_year.dart';
import 'dart:async';
import 'services/theme_mode.dart';
import 'services/home_layout.dart';
import 'services/pocket_theme.dart';
import 'services/transaction_view.dart';
import 'screens/dashboard_view.dart';
import 'screens/pocket_navigation.dart';
import 'screens/reports_screen.dart';
import 'services/bank_inbox.dart';
import 'screens/bank_sms_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/account_store.dart';
import 'data/entry_store.dart';
import 'data/fiscal_store.dart';
import 'models/entry.dart';
import 'models/finance_account.dart';
import 'screens/settings_screen.dart';
import 'screens/transactions_list_screen.dart';
import 'screens/transaction_screen.dart';
import 'services/dashboard.dart';

String formatRial(int rial) => displayToman(rial);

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
  await HomeLayout.load();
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
            theme: PocketTheme.build(Brightness.light),
            darkTheme: PocketTheme.build(Brightness.dark),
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
  PocketDestination destination = PocketDestination.home;
  bool loading = true, weekly = true, busy = false;
  int monthOffset = 0;
  String? error;
  Timer? smsTimer;
  int? pendingSms, pendingSmsToday;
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
          final now = DateTime.now();
          pendingSmsToday = pending.where((message) {
            final received = message.received;
            return received.year == now.year &&
                received.month == now.month &&
                received.day == now.day;
          }).length;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          pendingSms = null;
          pendingSmsToday = null;
        });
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

  Future<void> add({EntryKind? requestedKind, String? bankId}) async {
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
    final kind = requestedKind ??
        await showModalBottomSheet<EntryKind>(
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
                  ListTile(
                      leading: const Icon(Icons.swap_horiz),
                      title: const Text('انتقال'),
                      onTap: () => Navigator.pop(context, EntryKind.transfer)),
                ])));
    if (!mounted || kind == null) return;
    final entry = await Navigator.of(context).push<Entry>(MaterialPageRoute(
        builder: (_) => TransactionScreen(kind: kind, bankAccountId: bankId)));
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

  void select(PocketDestination value) {
    if (destination == value) return;
    setState(() => destination = value);
    if (value == PocketDestination.home) load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final selectedMonth = shiftJalaliMonth(now, monthOffset);
    final month = entries.where((e) => sameJalaliMonth(e.date, selectedMonth));
    int sum(EntryKind kind) => month
        .where((e) => e.kind == kind)
        .fold(0, (a, e) => a + e.amountInRial);
    final groups = expenseGroups(entries, weekly, now).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final names = {for (final a in accounts) a.id: a.name};
    final banks = accounts.where((a) => a.parentId == 'bank').toList();
    final home = Scaffold(
      appBar: AppBar(
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          _BrandMark(),
          SizedBox(width: 10),
          Text('کیف پول من'),
        ]),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: TextButton(onPressed: load, child: Text(error!)))
              : DashboardView(
                  selectedMonth: selectedMonth,
                  onMonthChanged: (delta) => setState(() =>
                      monthOffset = (monthOffset + delta).clamp(-1200, 0)),
                  income: sum(EntryKind.income),
                  expense: sum(EntryKind.expense),
                  groups: groups,
                  names: names,
                  banks: banks,
                  balances: {
                    for (final bank in banks)
                      bank.id: balanceAt(bank, entries, years, now),
                  },
                  weekly: weekly,
                  onPeriodChanged: (value) => setState(() => weekly = value),
                  onTransactions: () => select(PocketDestination.transactions),
                  onSms: () => open(const BankSmsScreen()),
                  onBankAction: (kind, id) =>
                      add(requestedKind: kind, bankId: id),
                  smsSupported: BankInbox.supported,
                  smsPermission: smsPermission,
                  pendingSms: pendingSms,
                  pendingSmsToday: pendingSmsToday,
                  onRefresh: load,
                ),
    );
    final page = switch (destination) {
      PocketDestination.home => home,
      PocketDestination.transactions => const TransactionsListScreen(),
      PocketDestination.reports => const ReportsScreen(),
      PocketDestination.settings => const SettingsScreen(),
    };
    return PocketNavigation(
      selected: destination,
      onSelected: select,
      onAdd: loading || busy || error != null ? null : () => add(),
      child: page,
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [PocketTheme.indigo, Color(0xff7967e4)],
          ),
          borderRadius: BorderRadius.circular(13),
        ),
        child: const Icon(Icons.account_balance_wallet_rounded,
            color: Colors.white, size: 21),
      );
}
