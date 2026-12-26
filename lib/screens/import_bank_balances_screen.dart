import '../services/pocket_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../models/bank_observation.dart';
import '../models/finance_account.dart';
import '../models/fiscal_year.dart';
import '../services/parmis_import.dart';
import '../services/import_balances.dart';
import '../services/money_input.dart';
import '../services/persian_calendar.dart';
import '../services/ids.dart';
import 'transaction_pickers.dart';

class ImportBankBalancesScreen extends StatefulWidget {
  final ParmisPlan plan;
  const ImportBankBalancesScreen({super.key, required this.plan});
  @override
  State<ImportBankBalancesScreen> createState() =>
      _ImportBankBalancesScreenState();
}

class _ImportBankBalancesScreenState extends State<ImportBankBalancesScreen> {
  late final List<FinanceAccount> banks;
  late final List<FiscalYear> years;
  late FiscalYear year;
  late DateTime at;
  FiscalYear? proposed;
  final fields = <String, TextEditingController>{};
  String? error;

  @override
  void initState() {
    super.initState();
    banks = widget.plan.accounts.where((a) => a.parentId == 'bank').toList();
    years = [...widget.plan.years]..sort((a, b) => a.start.compareTo(b.start));
    final now = DateTime.now();
    proposed = proposeCurrentYear(years, now, newId());
    if (proposed != null) {
      years.add(proposed!);
      years.sort((a, b) => a.start.compareTo(b.start));
    }
    if (years.isEmpty) {
      final j = Jalali.fromDateTime(now);
      years.add(FiscalYear(
          id: newId(),
          name: j.year.toString(),
          start: Jalali(j.year, 1, 1).toDateTime(),
          end: Jalali(j.year, 12, Jalali(j.year, 12, 1).monthLength)
              .toDateTime()));
    }
    year = years.lastWhere((y) => validBalanceDate(y, now, now),
        orElse: () => years.lastWhere((y) => !y.start.isAfter(now),
            orElse: () => years.first));
    at = defaultDate(year);
    for (final bank in banks) {
      fields[bank.id] = TextEditingController(text: calculated(bank, year, at));
    }
  }

  String calculated(FinanceAccount bank, FiscalYear period, DateTime date) =>
      formatToman(provisionalImportBalance(
          bank, period, widget.plan.entries, years, date));

  DateTime defaultDate(FiscalYear y) {
    final now = DateTime.now();
    if (validBalanceDate(y, now, now)) return now;
    return fiscalLastInstant(y).isBefore(now)
        ? fiscalLastInstant(y)
        : FiscalYear.day(y.start);
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void changePeriod(FiscalYear next, DateTime date) {
    setState(() {
      year = next;
      at = date;
      error = null;
      for (final bank in banks) {
        fields[bank.id]!.text = calculated(bank, next, date);
      }
    });
  }

  Future<void> pickDate() async {
    final date = await showDialog<DateTime>(
        context: context, builder: (_) => JalaliTumbler(initial: at));
    if (date == null || !mounted) return;
    if (!validBalanceDate(year, date, DateTime.now())) {
      setState(() =>
          error = 'زمان مانده باید در سال انتخاب‌شده و حداکثر تا اکنون باشد.');
      return;
    }
    changePeriod(
        year,
        DateTime(date.year, date.month, date.day, at.hour, at.minute, at.second,
            at.millisecond, at.microsecond));
  }

  void submit() {
    if (!validBalanceDate(year, at, DateTime.now())) {
      setState(() => error = 'زمان معتبر برای این سال انتخاب کنید.');
      return;
    }
    final openings = <String, int>{};
    final observations = <BankObservation>[];
    for (final bank in banks) {
      final actual = parseTomanRial(fields[bank.id]!.text);
      if (actual == null) {
        setState(
            () => error = 'مانده واقعی همه بانک‌ها را به تومان وارد کنید.');
        return;
      }
      openings[bank.id] =
          importOpening(actual, bank.id, year, widget.plan.entries, at);
      observations.add(BankObservation(
          id: newId(),
          accountId: bank.id,
          at: at,
          balanceRial: actual,
          source: 'parmis-import'));
    }
    final updated = years
        .where((y) => y.id != proposed?.id || year.id == proposed?.id)
        .map((y) => y.id == year.id
            ? y.confirmOpenings({...y.bankOpeningRial, ...openings})
            : proposed?.id == year.id && !y.closed && y.end.isBefore(year.start)
                ? y.close()
                : y)
        .toList();
    Navigator.pop(context, widget.plan.withBalances(updated, observations));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('مانده بانک پیش از ایمپورت')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const PocketPageBanner(
          title: 'مانده بانک پس از ورود',
          subtitle: 'مانده واقعی و زمان آن را برای هر حساب وارد کنید.',
          icon: Icons.account_balance_rounded,
        ),
        const Text(
            'مانده واقعی هر بانک را در زمان مشخص وارد کنید. مانده ابتدای سال با کسر گردش ثبت‌شده تا آن زمان محاسبه می‌شود.'),
        const SizedBox(height: 12),
        DropdownButton<FiscalYear>(
            isExpanded: true,
            value: year,
            items: [
              for (final y in years)
                DropdownMenuItem(
                    value: y,
                    child: Text(
                        '${y.name} · ${formatJalali(y.start)} تا ${formatJalali(y.end)}')),
            ],
            onChanged: (v) {
              if (v != null) changePeriod(v, defaultDate(v));
            }),
        ListTile(
            title: const Text('زمان مانده واقعی'),
            subtitle: Text(
                '${formatJalali(at)} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}'),
            trailing: const Icon(Icons.edit_calendar),
            onTap: pickDate),
        const Text(
            'با تغییر سال یا زمان، مانده‌های محاسباتی دوباره در کادرها قرار می‌گیرند.'),
        if (proposed != null && year.id == proposed!.id)
          const Text(
              'سال جاری در پشتیبان وجود ندارد. با تأیید، این بازه به سال‌های مالی افزوده و سال‌های باز پایان‌یافته بسته می‌شوند.'),
        for (final bank in banks)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bank.name,
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                            'مانده محاسباتی فعلی: ${formatToman(provisionalImportBalance(bank, year, widget.plan.entries, years, at))} تومان'),
                        TextField(
                            controller: fields[bank.id],
                            keyboardType: const TextInputType.numberWithOptions(
                                signed: true, decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'مانده واقعی در زمان انتخاب‌شده',
                                suffixText: 'تومان'),
                            onChanged: (_) => setState(() {})),
                        if (parseTomanRial(fields[bank.id]!.text) != null)
                          Text(
                              'مانده ابتدای سال پس از اصلاح: ${formatToman(importOpening(parseTomanRial(fields[bank.id]!.text)!, bank.id, year, widget.plan.entries, at))} تومان'),
                      ]))),
        if (error != null) Text(error!),
        FilledButton(
            onPressed: submit, child: const Text('تأیید مانده‌ها و ادامه')),
      ]));
}
