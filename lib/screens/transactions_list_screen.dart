import 'package:material_ui/material_ui.dart';
import '../data/account_store.dart';
import '../data/entry_store.dart';
import '../data/family_store.dart';
import '../data/fiscal_store.dart';
import '../models/entry.dart';
import '../models/family_member.dart';
import '../models/finance_account.dart';
import '../services/persian_calendar.dart';
import '../services/transaction_view.dart';
import 'transaction_card.dart';
import 'transaction_filter_sheet.dart';
import 'transaction_screen.dart';

class TransactionsListScreen extends StatefulWidget {
  const TransactionsListScreen({super.key});
  @override
  State<TransactionsListScreen> createState() => _TransactionsListScreenState();
}

class _TransactionsListScreenState extends State<TransactionsListScreen> {
  List<Entry> entries = [];
  List<FinanceAccount> accounts = [];
  List<FamilyMember> members = [];
  TransactionFilters filters = const TransactionFilters();
  TransactionFlow? flow;
  final Set<DateTime> collapsed = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final e = await EntryStore().load();
      final a = await AccountStore().load();
      final m = await FamilyStore().load();
      if (mounted)
        setState(() {
          entries = e;
          accounts = a;
          members = m;
          loading = false;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن تراکنش‌ها ناموفق بود.';
        });
    }
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> edit(Entry e) async {
    if (!await FiscalStore().permits(e.date)) {
      message('سال مالی این تراکنش بسته یا منقضی شده است.');
      return;
    }
    if (!mounted) return;
    final result = await Navigator.of(context).push<Entry>(MaterialPageRoute(
        builder: (_) => TransactionScreen(kind: e.kind, existing: e)));
    if (result == null || !mounted) return;
    try {
      final current = await EntryStore().load();
      await EntryStore()
          .save(current.map((x) => x.id == e.id ? result : x).toList());
      await load();
    } catch (_) {
      message('ذخیره تغییرات ناموفق بود.');
    }
  }

  Future<void> remove(Entry e) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('حذف تراکنش؟'),
                content: const Text('این تراکنش از فهرست حذف می‌شود.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('حذف'))
                ]));
    if (ok != true || !mounted) return;
    try {
      final current = await EntryStore().load();
      await EntryStore().save(current.where((x) => x.id != e.id).toList());
      await load();
    } catch (_) {
      message('حذف تراکنش ناموفق بود.');
    }
  }

  Future<void> openFilters() async {
    final result = await showModalBottomSheet<TransactionFilters>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 640),
        builder: (_) => TransactionFilterSheet(
            initial: filters, accounts: accounts, members: members));
    if (result != null && mounted) setState(() => filters = result);
  }

  void reset() => setState(() {
        filters = const TransactionFilters();
        flow = null;
      });

  String accountName(String? id) {
    final found = accounts.where((a) => a.id == id);
    return found.isEmpty ? 'حساب نامشخص' : found.first.name;
  }

  Widget widthBox(Widget child) => Center(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: child)));

  Widget header(int count) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final chips = <(String, String)>[
      if (filters.start != null || filters.end != null)
        (
          'date',
          '${filters.start == null ? 'آغاز' : persianDigits(formatJalali(filters.start!))} تا ${filters.end == null ? 'پایان' : persianDigits(formatJalali(filters.end!))}'
        ),
      if (filters.source != null)
        ('source', 'مبدأ: ${accountName(filters.source)}'),
      if (filters.destination != null)
        ('destination', 'مقصد: ${accountName(filters.destination)}'),
      if (filters.member != null) ('member', 'عضو خانواده'),
      if (filters.minRial != null || filters.maxRial != null)
        (
          'amount',
          'مبلغ: ${filters.minRial == null ? '۰' : displayToman(filters.minRial!)} تا ${filters.maxRial == null ? 'بدون سقف' : displayToman(filters.maxRial!)}'
        ),
    ];
    return widthBox(Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 20),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
              decoration: BoxDecoration(
                  color: colors.primaryContainer.withAlpha(115),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.outlineVariant)),
              padding: const EdgeInsets.all(18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(14)),
                          child: Icon(Icons.receipt_long_outlined,
                              color: colors.onPrimaryContainer)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('گردش حساب‌ها',
                                style: theme.textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            Text('${persianDigits(count.toString())} تراکنش',
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: colors.onSurfaceVariant)),
                          ])),
                      FilledButton.tonalIcon(
                          onPressed: openFilters,
                          icon: const Icon(Icons.tune),
                          label: const Text('فیلتر')),
                    ]),
                    const SizedBox(height: 16),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      ChoiceChip(
                          label: const Text('همه'),
                          selected: flow == null,
                          onSelected: (_) => setState(() => flow = null)),
                      for (final f in TransactionFlow.values)
                        ChoiceChip(
                            label: Text(f.label),
                            avatar: Icon(f.icon, size: 16),
                            selected: flow == f,
                            onSelected: (_) => setState(() => flow = f)),
                    ]),
                  ])),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final chip in chips)
                InputChip(
                    label: Text(chip.$2, overflow: TextOverflow.ellipsis),
                    onDeleted: () =>
                        setState(() => filters = filters.without(chip.$1))),
              TextButton(onPressed: reset, child: const Text('پاک کردن همه')),
            ]),
          ],
        ])));
  }

  Widget dayHeader(DateTime day, int count) {
    final theme = Theme.of(context);
    const weekdays = [
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنجشنبه',
      'جمعه',
      'شنبه',
      'یکشنبه'
    ];
    return widthBox(InkWell(
        onTap: () => setState(() {
              if (!collapsed.remove(day)) collapsed.add(day);
            }),
        child: Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: Semantics(
                header: true,
                child: Row(children: [
                  Icon(Icons.calendar_today_outlined,
                      size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          '${weekdays[day.weekday - 1]}، ${persianDigits(formatJalali(day))}',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700))),
                  Icon(collapsed.contains(day)
                      ? Icons.expand_more
                      : Icons.expand_less),
                  Text('${persianDigits(count.toString())} مورد',
                      style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ])))));
  }

  @override
  Widget build(BuildContext context) {
    final byId = {for (final a in accounts) a.id: a};
    final matching = entries.where((e) =>
        filters.matches(e) &&
        (flow == null || transactionFlow(e, byId) == flow));
    final groups = groupTransactions(matching);
    final rows = <(DateTime, int, Entry?)>[
      for (final g in groups) ...[
        (g.day, g.entries.length, null),
        if (!collapsed.contains(g.day))
          for (final e in g.entries) (g.day, 0, e)
      ],
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('تراکنش‌ها'), actions: [
        if (groups.isNotEmpty)
          IconButton(
            tooltip: groups.every((g) => collapsed.contains(g.day))
                ? 'باز کردن همه'
                : 'بستن همه',
            icon: Icon(groups.every((g) => collapsed.contains(g.day))
                ? Icons.unfold_more
                : Icons.unfold_less),
            onPressed: () => setState(() {
              if (groups.every((g) => collapsed.contains(g.day))) {
                collapsed.removeAll(groups.map((g) => g.day));
              } else {
                collapsed.addAll(groups.map((g) => g.day));
              }
            }),
          ),
        if (filters.active || flow != null)
          IconButton(
              tooltip: 'پاک کردن فیلترها',
              onPressed: reset,
              icon: const Icon(Icons.filter_alt_off_outlined)),
      ]),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: TextButton(onPressed: load, child: Text(error!)))
              : RefreshIndicator(
                  onRefresh: load,
                  child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                            child: header(groups.fold(
                                0, (n, g) => n + g.entries.length))),
                        if (rows.isEmpty)
                          SliverToBoxAdapter(
                              child: widthBox(Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 48),
                                  child: Column(children: [
                                    Icon(Icons.manage_search,
                                        size: 48,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outline),
                                    const SizedBox(height: 12),
                                    Text(filters.active || flow != null
                                        ? 'تراکنشی مطابق فیلتر پیدا نشد.'
                                        : 'هنوز تراکنشی ثبت نشده است.'),
                                    if (filters.active || flow != null)
                                      TextButton(
                                          onPressed: reset,
                                          child:
                                              const Text('پاک کردن فیلترها')),
                                  ])))),
                        SliverList.builder(
                            itemCount: rows.length,
                            itemBuilder: (context, index) {
                              final row = rows[index], e = row.$3;
                              if (e == null) return dayHeader(row.$1, row.$2);
                              return widthBox(TransactionCard(
                                  key: ValueKey(e.id),
                                  entry: e,
                                  flow: transactionFlow(e, byId),
                                  accounts: byId,
                                  onEdit: () => edit(e),
                                  onDelete: () => remove(e)));
                            }),
                        const SliverToBoxAdapter(child: SizedBox(height: 20)),
                      ])),
    );
  }
}
