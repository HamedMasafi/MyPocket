import 'transaction_screen.dart';
import '../data/fiscal_store.dart';
import 'package:flutter/material.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import '../data/entry_store.dart';
import '../data/account_store.dart';
import '../data/family_store.dart';
import '../services/persian_calendar.dart';
import '../models/fiscal_year.dart';
import 'transaction_pickers.dart';

class TransactionsListScreen extends StatefulWidget {
  const TransactionsListScreen({super.key});
  @override
  State<TransactionsListScreen> createState() => _TransactionsListScreenState();
}

class _TransactionsListScreenState extends State<TransactionsListScreen> {
  List<Entry> entries = [];
  List<FinanceAccount> accounts = [];
  List<FamilyMember> members = [];
  DateTime? start, end;
  String? account, member;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final e = await EntryStore().load(),
        a = await AccountStore().load(),
        m = await FamilyStore().load();
    if (mounted)
      setState(() {
        entries = e;
        accounts = a;
        members = m;
        loading = false;
      });
  }

  Future<void> pick(bool first) async {
    final d = await showDialog<DateTime>(
        context: context,
        builder: (_) =>
            JalaliTumbler(initial: (first ? start : end) ?? DateTime.now()));
    if (d != null && mounted)
      setState(() {
        if (first) {
          start = FiscalYear.day(d);
        } else {
          end = FiscalYear.day(d);
        }
      });
  }

  Future<void> edit(Entry e) async {
    if (!await FiscalStore().permits(e.date)) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('سال مالی این تراکنش بسته یا منقضی شده است.')));
      return;
    }
    if (!mounted) return;
    final result = await Navigator.of(context).push<Entry>(MaterialPageRoute(
        builder: (_) => TransactionScreen(kind: e.kind, existing: e)));
    if (result == null || !mounted) return;
    final current = await EntryStore().load();
    await EntryStore()
        .save(current.map((x) => x.id == e.id ? result : x).toList());
    await load();
  }

  Future<void> remove(Entry e) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) =>
            AlertDialog(title: const Text('حذف تراکنش؟'), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('انصراف')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('حذف'))
            ]));
    if (ok == true) {
      await EntryStore().save(entries.where((x) => x.id != e.id).toList());
      await load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = entries.where((e) {
      final day = FiscalYear.day(e.date);
      return (start == null || !day.isBefore(start!)) &&
          (end == null || !day.isAfter(end!)) &&
          (account == null ||
              e.sourceAccountId == account ||
              e.destinationAccountId == account) &&
          (member == null || e.memberIds.contains(member));
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
        appBar: AppBar(title: const Text('تراکنش‌ها'), actions: [
          IconButton(
              tooltip: 'پاک کردن فیلتر',
              onPressed: () => setState(() {
                    start = null;
                    end = null;
                    account = null;
                    member = null;
                  }),
              icon: const Icon(Icons.filter_alt_off)),
        ]),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                ExpansionTile(title: const Text('فیلتر پیشرفته'), children: [
                  ListTile(
                      title: const Text('از تاریخ'),
                      subtitle:
                          Text(start == null ? 'همه' : formatJalali(start!)),
                      onTap: () => pick(true)),
                  ListTile(
                      title: const Text('تا تاریخ'),
                      subtitle: Text(end == null ? 'همه' : formatJalali(end!)),
                      onTap: () => pick(false)),
                  DropdownButton<String>(
                      isExpanded: true,
                      value: account,
                      hint: const Text('حساب'),
                      items: [
                        const DropdownMenuItem<String>(
                            value: null, child: Text('همه حساب‌ها')),
                        for (final a in accounts)
                          DropdownMenuItem(value: a.id, child: Text(a.name)),
                      ],
                      onChanged: (v) => setState(() => account = v)),
                  DropdownButton<String>(
                      isExpanded: true,
                      value: member,
                      hint: const Text('عضو خانواده'),
                      items: [
                        const DropdownMenuItem<String>(
                            value: null, child: Text('همه اعضا')),
                        for (final m in members)
                          DropdownMenuItem(value: m.id, child: Text(m.name)),
                      ],
                      onChanged: (v) => setState(() => member = v)),
                ]),
                if (filtered.isEmpty) const Text('تراکنشی یافت نشد.'),
                for (final e in filtered)
                  ListTile(
                      leading: Icon(e.kind == EntryKind.income
                          ? Icons.south_west
                          : Icons.north_east),
                      title: Text(e.category),
                      subtitle: Text(
                          '${formatJalali(e.date)} · ${e.note}\n${e.amountInRial / 10} تومان'),
                      trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') edit(e);
                            if (action == 'delete') remove(e);
                          },
                          itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'edit', child: Text('ویرایش')),
                                PopupMenuItem(
                                    value: 'delete', child: Text('حذف')),
                              ])),
              ]));
  }
}
