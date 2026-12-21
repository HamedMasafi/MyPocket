import '../data/fiscal_store.dart';
import '../services/ids.dart';
import 'package:flutter/material.dart';
import '../data/account_store.dart';
import '../data/family_store.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import '../services/persian_calendar.dart';
import 'transaction_pickers.dart';

class TransactionScreen extends StatefulWidget {
  final EntryKind kind;
  final int? initialRial;
  final DateTime? initialDate;
  final Entry? existing;
  final String? bankAccountId, smsId;
  const TransactionScreen(
      {super.key,
      required this.kind,
      this.initialRial,
      this.initialDate,
      this.existing,
      this.bankAccountId,
      this.smsId});
  @override
  State<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends State<TransactionScreen> {
  List<FinanceAccount> accounts = [];
  List<FamilyMember> members = [];
  Set<String> selectedMembers = {};
  String? source, destination, error;
  int amount = 0;
  int remainder = 0;
  DateTime date = DateTime.now();
  final note = TextEditingController();
  bool loading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    if (widget.initialRial != null) {
      amount = widget.initialRial! ~/ 10;
      remainder = widget.initialRial! % 10;
    }
    if (widget.initialDate != null) date = widget.initialDate!;
    final old = widget.existing;
    if (old != null) {
      amount = old.amount;
      remainder = old.rialRemainder;
      date = old.date;
      source = old.sourceAccountId;
      destination = old.destinationAccountId;
      selectedMembers = old.memberIds.toSet();
      note.text = old.note;
    } else if (widget.kind == EntryKind.expense) {
      source = widget.bankAccountId;
    } else if (widget.kind == EntryKind.income) {
      destination = widget.bankAccountId;
    }
    load();
  }

  Future<void> load() async {
    try {
      final a = await AccountStore().load();
      final m = await FamilyStore().load();
      if (mounted)
        setState(() {
          accounts = a;
          members = m;
          loading = false;
          loadError = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          loadError = 'خواندن حساب‌ها یا اعضا ناموفق بود';
        });
    }
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> pickAccount(bool isSource) async {
    final id = await showDialog<String>(
        context: context,
        builder: (_) => AccountPicker(
              accounts: accounts,
              selected: isSource ? source : destination,
              title: isSource ? 'حساب مبدأ' : 'حساب مقصد',
            ));
    if (mounted && id != null)
      setState(() {
        if (isSource) {
          source = id;
        } else {
          destination = id;
        }
      });
  }

  String accountLabel(String? id) {
    final found = accounts.where((a) => a.id == id);
    return found.isEmpty ? 'انتخاب حساب' : accountPath(found.first, accounts);
  }

  Future<void> submit() async {
    if (source == null ||
        destination == null ||
        source == destination ||
        (amount <= 0 && remainder == 0)) {
      setState(() => error = 'دو حساب متفاوت و مبلغ مثبت را انتخاب کنید.');
      return;
    }
    final year = await FiscalStore().permittedYear(date);
    if ((widget.existing != null &&
            !await FiscalStore().permits(widget.existing!.date)) ||
        year == null) {
      if (mounted)
        setState(() => error =
            'سال مالی باز و معتبر لازم است. سال مالی را در تنظیمات بررسی کنید.');
      return;
    }
    if (!mounted) return;
    final categoryId = widget.kind == EntryKind.expense ? destination : source;
    final category = accounts.firstWhere((a) => a.id == categoryId).name;
    Navigator.pop(
        context,
        Entry(
          id: widget.existing?.id ?? newId(),
          smsId: widget.existing?.smsId ?? widget.smsId,
          fiscalYearId: year.id,
          kind: widget.kind,
          amount: amount,
          rialRemainder: remainder,
          category: category,
          note: note.text.trim(),
          date: date,
          sourceAccountId: source,
          destinationAccountId: destination,
          memberIds: selectedMembers.toList(),
        ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.existing != null
                ? 'ویرایش تراکنش'
                : widget.kind == EntryKind.expense
                    ? 'پرداخت جدید'
                    : 'دریافت جدید')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : loadError != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(loadError!),
                    TextButton(
                        onPressed: load, child: const Text('تلاش دوباره')),
                  ]))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Card(
                        child: ListTile(
                            title: const Text('حساب مبدأ'),
                            subtitle: Text(accountLabel(source)),
                            trailing: const Icon(Icons.account_tree_outlined),
                            onTap: () => pickAccount(true))),
                    Card(
                        child: ListTile(
                            title: const Text('حساب مقصد'),
                            subtitle: Text(accountLabel(destination)),
                            trailing: const Icon(Icons.account_tree_outlined),
                            onTap: () => pickAccount(false))),
                    Card(
                        child: ListTile(
                            title: const Text('مبلغ'),
                            subtitle: Text(amount.toString() +
                                (remainder == 0
                                    ? ''
                                    : '.' + remainder.toString()) +
                                ' تومان'),
                            trailing: const Icon(Icons.calculate_outlined),
                            onTap: () async {
                              final value = await showDialog<int>(
                                  context: context,
                                  builder: (_) =>
                                      AmountCalculator(initial: amount));
                              if (mounted && value != null)
                                setState(() {
                                  amount = value;
                                  remainder = 0;
                                });
                            })),
                    Card(
                        child: ListTile(
                            title: const Text('تاریخ و زمان'),
                            subtitle: Text(formatJalali(date) +
                                '  ' +
                                date.hour.toString().padLeft(2, '0') +
                                ':' +
                                date.minute.toString().padLeft(2, '0')),
                            trailing: const Icon(Icons.access_time),
                            onTap: () async {
                              final value = await showDialog<DateTime>(
                                  context: context,
                                  builder: (_) => JalaliTumbler(initial: date));
                              if (mounted && value != null)
                                setState(() => date = value);
                            })),
                    Card(
                        child: ListTile(
                            title: const Text('اعضای خانواده'),
                            subtitle: Text(selectedMembers.isEmpty
                                ? 'بدون انتخاب'
                                : members
                                    .where(
                                        (m) => selectedMembers.contains(m.id))
                                    .map((m) => m.name)
                                    .join('، ')),
                            trailing: const Icon(Icons.people_outline),
                            onTap: () async {
                              final value = await showDialog<Set<String>>(
                                  context: context,
                                  builder: (_) => MembersPicker(
                                      members: members,
                                      selected: selectedMembers));
                              if (mounted && value != null)
                                setState(() => selectedMembers = value);
                            })),
                    TextField(
                        controller: note,
                        maxLines: 3,
                        decoration:
                            const InputDecoration(labelText: 'توضیحات')),
                    const SizedBox(height: 16),
                    if (error != null)
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    FilledButton(
                        onPressed: submit,
                        child: Text(widget.existing == null
                            ? 'ثبت تراکنش'
                            : 'ذخیره تغییرات')),
                  ]),
      );
}
