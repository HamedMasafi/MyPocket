import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../data/entry_store.dart';
import '../models/entry.dart';
import '../services/income_expense_report.dart';
import '../services/persian_calendar.dart';
import '../services/pocket_theme.dart';
import '../services/transaction_view.dart';
import 'share_chart.dart';
import 'transaction_pickers.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('گزارش‌ها')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const PocketPageBanner(
              title: 'مرکز گزارش‌ها',
              subtitle: 'نوع گزارش مورد نظر را انتخاب کنید.',
              icon: Icons.bar_chart_rounded),
          Card(
              child: ListTile(
            leading: const PocketIcon(icon: Icons.pie_chart_rounded),
            title: const Text('درآمد و هزینه'),
            subtitle: const Text('نمودار و جزئیات در بازه تاریخی'),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const IncomeExpenseScreen())),
          )),
        ]),
      );
}

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});
  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  late DateTime start, end;
  List<Entry>? entries;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final j = Jalali.fromDateTime(now);
    start = Jalali(j.year, j.month, 1).toDateTime();
    end = DateTime(now.year, now.month, now.day);
    load();
  }

  Future<void> load() async {
    try {
      final data = await EntryStore().load();
      if (mounted)
        setState(() {
          entries = data;
          failed = false;
        });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> pick(bool first) async {
    final value = await showDialog<DateTime>(
        context: context,
        builder: (_) => JalaliTumbler(initial: first ? start : end));
    if (value == null || !mounted) return;
    final day = DateTime(value.year, value.month, value.day);
    setState(() {
      if (first) {
        start = day;
        if (end.isBefore(start)) end = start;
      } else {
        end = day;
        if (start.isAfter(end)) start = end;
      }
    });
  }

  Widget details(
      String title, Map<String, int> groups, int total, Color color) {
    final theme = Theme.of(context);
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PocketSectionTitle(title: title, icon: Icons.list_alt_rounded),
        const SizedBox(height: 8),
        Text('${displayToman(total)} تومان',
            style: theme.textTheme.titleLarge
                ?.copyWith(color: color, fontWeight: FontWeight.w700)),
        if (groups.isEmpty)
          const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('تراکنشی در این بازه ثبت نشده است.')),
        for (final item in groups.entries)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(child: Text(item.key)),
                Text('${displayToman(item.value)} تومان',
                    style: theme.textTheme.labelLarge),
              ])),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final report =
        IncomeExpenseReport.forRange(entries ?? const [], start, end);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('گزارش درآمد و هزینه')),
      body: failed
          ? Center(
              child:
                  TextButton(onPressed: load, child: const Text('تلاش دوباره')))
          : entries == null
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const PocketSectionTitle(
                                      title: 'بازه گزارش',
                                      icon: Icons.date_range_rounded),
                                  const SizedBox(height: 12),
                                  Wrap(spacing: 8, runSpacing: 8, children: [
                                    OutlinedButton.icon(
                                        onPressed: () => pick(true),
                                        icon: const Icon(Icons.event_rounded),
                                        label: Text(
                                            'از ${persianDigits(formatJalali(start))}')),
                                    OutlinedButton.icon(
                                        onPressed: () => pick(false),
                                        icon: const Icon(Icons.event_rounded),
                                        label: Text(
                                            'تا ${persianDigits(formatJalali(end))}')),
                                  ]),
                                ]))),
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(18),
                            child:
                                ShareChart(title: 'نسبت درآمد و هزینه', items: [
                              ('درآمد', report.incomeTotal),
                              ('هزینه', report.expenseTotal),
                            ]))),
                    Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: Text('جزئیات گزارش',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700))),
                    details('درآمدها', report.income, report.incomeTotal,
                        theme.colorScheme.tertiary),
                    details('هزینه‌ها', report.expense, report.expenseTotal,
                        theme.colorScheme.error),
                  ]),
                )),
    );
  }
}
