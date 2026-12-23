import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../data/account_store.dart';
import '../data/entry_store.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import '../services/account_report.dart';
import '../services/dashboard.dart' show jalaliMonthLabel;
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
          Card(
              child: ListTile(
            leading: const PocketIcon(icon: Icons.account_balance_rounded),
            title: const Text('گزارش حساب'),
            subtitle: const Text('گردش حساب روزانه، هفتگی یا ماهانه'),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const AccountReportScreen())),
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
    final monthStart = Jalali(j.year, j.month, 1).toDateTime();
    start = DateTime(monthStart.year, monthStart.month, monthStart.day);
    end = DateTime(now.year, now.month, now.day, 23, 59, 59);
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
    setState(() {
      if (first) {
        start = value;
        if (end.isBefore(start)) {
          end = DateTime(value.year, value.month, value.day, 23, 59, 59);
        }
      } else {
        end = DateTime(
            value.year, value.month, value.day, value.hour, value.minute, 59);
        if (start.isAfter(end)) {
          start = DateTime(value.year, value.month, value.day);
        }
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

class AccountReportScreen extends StatefulWidget {
  const AccountReportScreen({super.key});
  @override
  State<AccountReportScreen> createState() => _AccountReportScreenState();
}

class _AccountReportScreenState extends State<AccountReportScreen> {
  List<FinanceAccount> accounts = [];
  List<Entry> entries = [];
  String? accountId;
  bool loading = true, failed = false;
  late DateTime start, end;
  AccountReportPeriod period = AccountReportPeriod.daily;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final jalali = Jalali.fromDateTime(now);
    final monthStart = Jalali(jalali.year, jalali.month, 1).toDateTime();
    start = DateTime(monthStart.year, monthStart.month, monthStart.day);
    end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    load();
  }

  Future<void> load() async {
    try {
      final loadedAccounts = await AccountStore().load();
      final loadedEntries = await EntryStore().load();
      if (mounted)
        setState(() {
          accounts = loadedAccounts;
          entries = loadedEntries;
          loading = false;
          failed = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          failed = true;
        });
    }
  }

  Future<void> pickDate(bool first) async {
    final date = await showDialog<DateTime>(
        context: context,
        builder: (_) => JalaliTumbler(initial: first ? start : end));
    if (date == null || !mounted) return;
    setState(() {
      if (first) {
        start = date;
        if (end.isBefore(start)) {
          end = DateTime(date.year, date.month, date.day, 23, 59, 59);
        }
      } else {
        end = DateTime(
            date.year, date.month, date.day, date.hour, date.minute, 59);
        if (start.isAfter(end)) {
          start = DateTime(date.year, date.month, date.day);
        }
      }
    });
  }

  Future<void> pickAccount() async {
    final selected = await showDialog<String>(
        context: context,
        builder: (_) => AccountPicker(
            accounts: accounts,
            selected: accountId,
            title: 'انتخاب حساب'));
    if (selected != null && mounted) setState(() => accountId = selected);
  }

  String periodLabel(DateTime date) {
    if (period == AccountReportPeriod.monthly) return jalaliMonthLabel(date);
    if (period == AccountReportPeriod.weekly) {
      return '${formatJalali(date)} تا ${formatJalali(date.add(const Duration(days: 6)))}';
    }
    return formatJalali(date);
  }

  @override
  Widget build(BuildContext context) {
    final account = accounts.where((a) => a.id == accountId).firstOrNull;
    final report = accountId == null
        ? const AccountReport([])
        : AccountReport.forRange(entries, accountId!, start, end, period);
    final theme = Theme.of(context);
    return Scaffold(
        appBar: AppBar(title: const Text('گزارش حساب')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : failed
                ? Center(
                    child: TextButton(
                        onPressed: load, child: const Text('تلاش دوباره')))
                : Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 850),
                        child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Card(
                                  child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                title: const Text('حساب'),
                                                subtitle: Text(account == null
                                                    ? 'انتخاب حساب'
                                                    : accountPath(
                                                        account, accounts)),
                                                trailing: const Icon(
                                                    Icons.arrow_drop_down),
                                                onTap: pickAccount),
                                            const Divider(),
                                            Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                children: [
                                                  OutlinedButton.icon(
                                                      onPressed: () =>
                                                          pickDate(true),
                                                      icon: const Icon(
                                                          Icons.event_rounded),
                                                      label: Text(
                                                          'از ${persianDigits(formatJalali(start))}')),
                                                  OutlinedButton.icon(
                                                      onPressed: () =>
                                                          pickDate(false),
                                                      icon: const Icon(
                                                          Icons.event_rounded),
                                                      label: Text(
                                                          'تا ${persianDigits(formatJalali(end))}')),
                                                ]),
                                            const SizedBox(height: 12),
                                            DropdownButtonFormField<
                                                    AccountReportPeriod>(
                                                value: period,
                                                decoration:
                                                    const InputDecoration(
                                                        labelText:
                                                            'گروه‌بندی زمانی'),
                                                items: const [
                                                  DropdownMenuItem(
                                                      value: AccountReportPeriod
                                                          .daily,
                                                      child: Text('روزانه')),
                                                  DropdownMenuItem(
                                                      value: AccountReportPeriod
                                                          .weekly,
                                                      child: Text('هفتگی')),
                                                  DropdownMenuItem(
                                                      value: AccountReportPeriod
                                                          .monthly,
                                                      child: Text('ماهانه')),
                                                ],
                                                onChanged: (value) {
                                                  if (value != null)
                                                    setState(() =>
                                                        period = value);
                                                }),
                                          ]))),
                              Card(
                                  child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            const PocketSectionTitle(
                                                title: 'نمودار گردش حساب',
                                                icon: Icons.show_chart_rounded),
                                            const SizedBox(height: 12),
                                            if (accountId == null)
                                              const Text(
                                                  'برای نمایش نمودار، حسابی انتخاب کنید.')
                                            else if (report.receivedTotal == 0 &&
                                                report.paidTotal == 0)
                                              const Text(
                                                  'تراکنشی در این بازه ثبت نشده است.')
                                            else
                                              _AccountActivityChart(
                                                  report: report,
                                                  label: periodLabel,
                                                  incomeColor: theme
                                                      .colorScheme.tertiary,
                                                  expenseColor:
                                                      theme.colorScheme.error),
                                            if (accountId != null) ...[
                                              const SizedBox(height: 12),
                                              Wrap(
                                                  alignment:
                                                      WrapAlignment.center,
                                                  spacing: 20,
                                                  children: [
                                                    _ChartLegend(
                                                        color: theme
                                                            .colorScheme
                                                            .tertiary,
                                                        label: 'دریافت'),
                                                    _ChartLegend(
                                                        color: theme
                                                            .colorScheme.error,
                                                        label: 'پرداخت'),
                                                  ]),
                                            ],
                                          ]))),
                              if (accountId != null)
                                Card(
                                    child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              const PocketSectionTitle(
                                                  title: 'گردش در بازه‌ها',
                                                  icon: Icons.list_alt_rounded),
                                              const SizedBox(height: 8),
                                              for (final item in report.items)
                                                ListTile(
                                                  contentPadding:
                                                      EdgeInsets.zero,
                                                  title: Text(
                                                      periodLabel(item.start)),
                                                  subtitle: Text(
                                                      'دریافت: ${displayToman(item.received)} تومان · پرداخت: ${displayToman(item.paid)} تومان'),
                                                  trailing: SizedBox(
                                                      width: 100,
                                                      child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          alignment:
                                                              AlignmentDirectional
                                                                  .centerEnd,
                                                          child: Text(
                                                              '${item.net < 0 ? '−' : '+'}${displayToman(item.net.abs())}',
                                                              style: theme
                                                                  .textTheme
                                                                  .labelLarge
                                                                  ?.copyWith(
                                                                      color: item.net <
                                                                              0
                                                                          ? theme
                                                                              .colorScheme
                                                                              .error
                                                                          : theme
                                                                              .colorScheme
                                                                              .tertiary)))),
                                                ),
                                              if (report.items.isEmpty)
                                                const Text(
                                                    'تراکنشی در این بازه ثبت نشده است.'),
                                            ]))),
                            ]))));
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;
  const _ChartLegend({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label),
        ],
      );
}

class _AccountActivityChart extends StatelessWidget {
  final AccountReport report;
  final String Function(DateTime) label;
  final Color incomeColor, expenseColor;
  const _AccountActivityChart(
      {required this.report,
      required this.label,
      required this.incomeColor,
      required this.expenseColor});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, constraints) {
        final width =
            math.max(constraints.maxWidth, report.items.length * 54.0)
                .toDouble();
        return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
                width: width,
                child: Column(children: [
                  SizedBox(
                      height: 150,
                      child: CustomPaint(
                          size: Size(width, 150),
                          painter: _AccountActivityPainter(
                              report.items, incomeColor, expenseColor))),
                  Row(children: [
                    for (final item in report.items)
                      SizedBox(
                          width: width / report.items.length,
                          child: Text(label(item.start),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall)),
                  ]),
                ])));
      });
}

class _AccountActivityPainter extends CustomPainter {
  final List<AccountReportItem> items;
  final Color incomeColor, expenseColor;
  const _AccountActivityPainter(
      this.items, this.incomeColor, this.expenseColor);

  @override
  void paint(Canvas canvas, Size size) {
    final maxAmount = items.fold<int>(
        0, (maximum, item) {
      final amount = item.received > item.paid ? item.received : item.paid;
      return maximum > amount ? maximum : amount;
    });
    if (maxAmount == 0) return;
    final baseline = size.height - 8;
    final groupWidth = size.width / items.length;
    final barWidth = math.min(16.0, groupWidth * .28).toDouble();
    final scale = (size.height - 20) / maxAmount;
    canvas.drawLine(Offset(0, baseline), Offset(size.width, baseline),
        Paint()..color = const Color(0x55777777));
    for (var i = 0; i < items.length; i++) {
      final center = groupWidth * (i + .5);
      final item = items[i];
      final receivedHeight = item.received * scale;
      final paidHeight = item.paid * scale;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(center - barWidth - 1, baseline - receivedHeight,
                  barWidth, receivedHeight),
              const Radius.circular(4)),
          Paint()..color = incomeColor);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(center + 1, baseline - paidHeight, barWidth,
                  paidHeight),
              const Radius.circular(4)),
          Paint()..color = expenseColor);
    }
  }

  @override
  bool shouldRepaint(covariant _AccountActivityPainter oldDelegate) => true;
}
