import '../services/pocket_theme.dart';
import '../data/entry_store.dart';
import '../models/entry.dart';
import 'opening_balances_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../data/fiscal_store.dart';
import '../models/fiscal_year.dart';
import '../services/ids.dart';
import '../services/persian_calendar.dart';
import 'transaction_pickers.dart';

class FiscalYearScreen extends StatefulWidget {
  const FiscalYearScreen({super.key});
  @override
  State<FiscalYearScreen> createState() => _FiscalYearScreenState();
}

class _FiscalYearScreenState extends State<FiscalYearScreen> {
  List<FiscalYear> years = [];
  List<Entry> entries = [];
  bool loading = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final result = await FiscalStore().load();
    final e = await EntryStore().load();
    if (mounted)
      setState(() {
        years = result;
        entries = e;
        loading = false;
      });
  }

  Future<void> save(List<FiscalYear> next) async {
    await FiscalStore().save(next);
    if (mounted) setState(() => years = next);
  }

  Future<void> create() async {
    final result = await showDialog<FiscalYear>(
        context: context, builder: (_) => FiscalYearDialog(existing: years));
    if (result != null && mounted) {
      await save([...years, result]);
      if (mounted) await openings(result);
    }
  }

  Future<void> openings(FiscalYear year) async {
    await Navigator.of(context).push(MaterialPageRoute<bool>(
        builder: (_) => OpeningBalancesScreen(year: year)));
    if (mounted) await load();
  }

  Future<void> close(FiscalYear year) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('بستن سال مالی؟'),
                content:
                    const Text('پس از بستن، ثبت تراکنش در این سال ممکن نیست.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('بستن')),
                ]));
    if (ok == true && mounted)
      await save(years.map((y) => y.id == year.id ? y.close() : y).toList());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('سال‌های مالی')),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: loading || years.any((y) => !y.closed) ? null : create,
            icon: const Icon(Icons.add),
            label: const Text('سال مالی جدید')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                const PocketPageBanner(
                  title: 'دوره‌های مالی',
                  subtitle: 'سال مالی و مانده ابتدای بانک‌ها را مدیریت کنید.',
                  icon: Icons.date_range_rounded,
                ),
                if (years.isEmpty) const Text('ابتدا یک سال مالی تعریف کنید.'),
                for (final y in years)
                  Card(
                      child: Column(children: [
                    ListTile(
                        title: Text(y.name),
                        subtitle: Text(
                            '${formatJalali(y.start)} تا ${formatJalali(y.end)} · ${y.closed ? 'بسته' : y.openingsConfirmed ? 'باز' : 'در انتظار تأیید مانده'}')),
                    Text(
                        '${entries.where((e) => e.fiscalYearId == y.id).length} تراکنش'),
                    if (y.closed && !y.openingsConfirmed)
                      TextButton(
                          onPressed: () => openings(y),
                          child: const Text('تأیید مانده بانک‌ها')),
                    if (!y.closed)
                      Wrap(children: [
                        TextButton(
                            onPressed: () => openings(y),
                            child: const Text('تأیید مانده بانک‌ها')),
                        TextButton(
                            onPressed: () => close(y),
                            child: const Text('بستن سال')),
                      ]),
                  ])),
              ]),
      );
}

class FiscalYearDialog extends StatefulWidget {
  final List<FiscalYear> existing;
  const FiscalYearDialog({super.key, required this.existing});
  @override
  State<FiscalYearDialog> createState() => _FiscalYearDialogState();
}

class _FiscalYearDialogState extends State<FiscalYearDialog> {
  final name = TextEditingController();
  late DateTime start, end;
  String? error;
  @override
  void initState() {
    super.initState();
    final j = Jalali.fromDateTime(DateTime.now());
    final first = Jalali(j.year, 1, 1).toDateTime();
    final last =
        Jalali(j.year, 12, Jalali(j.year, 12, 1).monthLength).toDateTime();
    start = DateTime(first.year, first.month, first.day);
    end = DateTime(last.year, last.month, last.day, 23, 59, 59);
    name.text = j.year.toString();
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pick(bool first) async {
    final d = await showDialog<DateTime>(
        context: context,
        builder: (_) => JalaliTumbler(initial: first ? start : end));
    if (d != null && mounted)
      setState(() {
        if (first) {
          start = DateTime(d.year, d.month, d.day);
        } else {
          end = DateTime(d.year, d.month, d.day, 23, 59, 59);
        }
      });
  }

  void submit() {
    final s = FiscalYear.day(start), e = FiscalYear.day(end);
    if (name.text.trim().isEmpty ||
        !e.isAfter(s) ||
        widget.existing.any((y) =>
            !e.isBefore(FiscalYear.day(y.start)) &&
            !s.isAfter(FiscalYear.day(y.end)))) {
      setState(
          () => error = 'عنوان و بازه معتبر و بدون هم‌پوشانی انتخاب کنید.');
      return;
    }
    Navigator.pop(context,
        FiscalYear(id: newId(), name: name.text.trim(), start: s, end: e));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: const Text('تعریف سال مالی'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'عنوان')),
            ListTile(
                title: const Text('شروع'),
                subtitle: Text(formatJalali(start)),
                onTap: () => pick(true)),
            ListTile(
                title: const Text('پایان'),
                subtitle: Text(formatJalali(end)),
                onTap: () => pick(false)),
            if (error != null) Text(error!),
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('انصراف')),
            FilledButton(onPressed: submit, child: const Text('ذخیره'))
          ]);
}
