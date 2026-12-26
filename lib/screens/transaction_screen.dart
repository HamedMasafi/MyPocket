import '../data/fiscal_store.dart';
import '../services/ids.dart';
import 'package:material_ui/material_ui.dart';
import '../data/account_store.dart';
import '../data/family_store.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import '../services/persian_calendar.dart';
import 'transaction_pickers.dart';
import '../services/pocket_theme.dart';
import '../services/transaction_view.dart';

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
    } else if (widget.kind != EntryKind.income) {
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
              allowed: (account) {
                final needsMoneyAccount = widget.kind == EntryKind.transfer ||
                    (widget.kind == EntryKind.expense && isSource) ||
                    (widget.kind == EntryKind.income && !isSource);
                if (!needsMoneyAccount) return true;
                return accountSubtree(accounts, 'bank').contains(account.id) ||
                    accountSubtree(accounts, 'cash').contains(account.id);
              },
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
                    : widget.kind == EntryKind.transfer
                        ? 'انتقال جدید'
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
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Center(
                          child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const PocketSectionTitle(
                              title: 'جزئیات تراکنش',
                              icon: Icons.receipt_long_rounded,
                            ),
                            const SizedBox(height: 16),
                            PocketField(
                              title: 'حساب مبدأ',
                              value: accountLabel(source),
                              icon: Icons.account_tree_rounded,
                              onTap: () => pickAccount(true),
                            ),
                            PocketField(
                              title: 'حساب مقصد',
                              value: accountLabel(destination),
                              icon: Icons.account_tree_outlined,
                              onTap: () => pickAccount(false),
                            ),
                            PocketField(
                              title: 'مبلغ',
                              value:
                                  '${displayToman(amount * 10 + remainder)} تومان',
                              icon: Icons.calculate_rounded,
                              onTap: () async {
                                final value = await showModalBottomSheet<int>(
                                  context: context,
                                  useSafeArea: true,
                                  isScrollControlled: true,
                                  constraints:
                                      const BoxConstraints(maxWidth: 460),
                                  builder: (_) =>
                                      AmountCalculator(initial: amount),
                                );
                                if (mounted && value != null) {
                                  setState(() {
                                    amount = value;
                                    remainder = 0;
                                  });
                                }
                              },
                            ),
                            PocketField(
                              title: 'تاریخ و زمان',
                              value:
                                  '${formatJalali(date)}  ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
                              icon: Icons.event_rounded,
                              onTap: () async {
                                final value = await showDialog<DateTime>(
                                  context: context,
                                  builder: (_) => JalaliTumbler(initial: date),
                                );
                                if (mounted && value != null)
                                  setState(() => date = DateTime(
                                      value.year,
                                      value.month,
                                      value.day,
                                      date.hour,
                                      date.minute,
                                      date.second,
                                      date.millisecond,
                                      date.microsecond));
                              },
                            ),
                            PocketField(
                              title: 'اعضای خانواده',
                              value: selectedMembers.isEmpty
                                  ? 'بدون انتخاب'
                                  : members
                                      .where(
                                          (m) => selectedMembers.contains(m.id))
                                      .map((m) => m.name)
                                      .join('، '),
                              icon: Icons.people_rounded,
                              onTap: () async {
                                final value = await showDialog<Set<String>>(
                                  context: context,
                                  builder: (_) => MembersPicker(
                                      members: members,
                                      selected: selectedMembers),
                                );
                                if (mounted && value != null)
                                  setState(() => selectedMembers = value);
                              },
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: note,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'توضیحات',
                                alignLabelWithHint: true,
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (error != null) ...[
                              Text(error!,
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error)),
                              const SizedBox(height: 12),
                            ],
                            FilledButton.icon(
                              onPressed: submit,
                              icon: const Icon(Icons.check_rounded),
                              label: Text(widget.existing == null
                                  ? 'ثبت تراکنش'
                                  : 'ذخیره تغییرات'),
                            ),
                          ],
                        ),
                      )),
                    ],
                  ),
      );
}
