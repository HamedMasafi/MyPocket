import 'screens/family_screen.dart';
import 'screens/accounts_screen.dart';
import 'services/persian_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/entry_store.dart';
import 'models/entry.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyPocketApp());
}

class MyPocketApp extends StatelessWidget {
  const MyPocketApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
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
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff087f8c)),
      useMaterial3: true,
    ),
    home: const LedgerScreen(),
  );
}

String digits(String value) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var result = value;
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  return result;
}

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  final store = EntryStore();
  List<Entry> entries = [];
  bool loading = true;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await store.load();
      if (!mounted) return;
      setState(() { entries = result; loading = false; error = null; });
    } catch (_) {
      if (!mounted) return;
      setState(() { loading = false; error = 'خواندن اطلاعات ناموفق بود'; });
    }
  }

  Future<void> persist(List<Entry> next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await store.save(next);
      if (mounted) setState(() => entries = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ذخیره اطلاعات ناموفق بود')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> add() async {
    final entry = await showDialog<Entry>(
      context: context, builder: (_) => const EntryDialog(),
    );
    if (entry != null && mounted) await persist([...entries, entry]);
  }

  Future<void> remove(Entry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف تراکنش؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await persist(entries.where((e) => e.id != entry.id).toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    final income = entries.where((e) => e.kind == EntryKind.income)
        .fold<int>(0, (a, e) => a + e.amount);
    final expense = entries.where((e) => e.kind == EntryKind.expense)
        .fold<int>(0, (a, e) => a + e.amount);
    final sorted = [...entries]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(title: const Text('کیف پول من')),
      floatingActionButton: loading || error != null ? null : FloatingActionButton.extended(
        onPressed: busy ? null : add,
        icon: const Icon(Icons.add), label: const Text('ثبت تراکنش'),
      ),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error != null ? Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(error!), TextButton(onPressed: load, child: const Text('تلاش دوباره'))],
        ))
        : ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Card(child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('مانده کل'),
                Text('${income - expense} تومان', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text('درآمد: $income تومان'),
                Text('هزینه: $expense تومان'),
              ]),
            )),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const AccountsScreen(),
              )),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('مدیریت حساب‌ها'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const FamilyScreen(),
              )),
              icon: const Icon(Icons.family_restroom),
              label: const Text('اعضای خانواده'),
            ),
            const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('تراکنش‌ها')),
            if (sorted.isEmpty) const Text('هنوز تراکنشی ثبت نشده است.'),
            for (final e in sorted)
              ListTile(
                leading: Icon(e.kind == EntryKind.income ? Icons.south_west : Icons.north_east),
                title: Text(e.category),
                subtitle: Text('${e.note}\n${formatJalali(e.date)}'),
                isThreeLine: true,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${e.kind == EntryKind.income ? '+' : '-'}${e.amount}'),
                  IconButton(onPressed: busy ? null : () => remove(e), icon: const Icon(Icons.delete_outline)),
                ]),
              ),
          ],
        ),
    );
  }
}

class EntryDialog extends StatefulWidget {
  const EntryDialog({super.key});
  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog> {
  final amount = TextEditingController();
  final category = TextEditingController();
  final note = TextEditingController();
  EntryKind kind = EntryKind.expense;
  String? error;

  @override
  void dispose() {
    amount.dispose(); category.dispose(); note.dispose();
    super.dispose();
  }

  void submit() {
    final value = int.tryParse(digits(amount.text.trim()).replaceAll(',', '').replaceAll('٬', ''));
    if (value == null || value <= 0 || category.text.trim().isEmpty) {
      setState(() => error = 'مبلغ مثبت و دسته‌بندی را وارد کنید');
      return;
    }
    final now = DateTime.now();
    Navigator.pop(context, Entry(
      id: now.microsecondsSinceEpoch.toString(), kind: kind, amount: value,
      category: category.text.trim(), note: note.text.trim(), date: now,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('تراکنش جدید'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButton<EntryKind>(
        value: kind,
        items: const [
          DropdownMenuItem(value: EntryKind.expense, child: Text('هزینه')),
          DropdownMenuItem(value: EntryKind.income, child: Text('درآمد')),
        ],
        onChanged: (v) { if (v != null) setState(() => kind = v); },
      ),
      TextField(controller: amount, keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'مبلغ به تومان')),
      TextField(controller: category, decoration: const InputDecoration(labelText: 'دسته‌بندی')),
      TextField(controller: note, decoration: const InputDecoration(labelText: 'یادداشت')),
      if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
      FilledButton(onPressed: submit, child: const Text('ذخیره')),
    ],
  );
}
