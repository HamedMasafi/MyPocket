import '../services/pocket_theme.dart';
import 'package:material_ui/material_ui.dart';
import '../data/account_store.dart';
import '../data/entry_store.dart';
import '../data/fiscal_store.dart';
import '../data/bank_observation_store.dart';
import '../models/finance_account.dart';
import '../models/fiscal_year.dart';
import '../services/dashboard.dart';
import '../services/money_input.dart';
import '../services/persian_calendar.dart';

class OpeningBalancesScreen extends StatefulWidget {
  final FiscalYear year;
  const OpeningBalancesScreen({super.key, required this.year});
  @override
  State<OpeningBalancesScreen> createState() => _OpeningBalancesScreenState();
}

class _OpeningBalancesScreenState extends State<OpeningBalancesScreen> {
  List<FinanceAccount> banks = [];
  final fields = <String, TextEditingController>{};
  bool loading = true, saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final all = await AccountStore().load();
      final entries = await EntryStore().load();
      final years = await FiscalStore().load();
      final observations = await BankObservationStore().load();
      if (!mounted) return;
      banks = all.where((a) => a.parentId == 'bank').toList();
      for (final bank in banks) {
        final value = widget.year.bankOpeningRial[bank.id] ??
            suggestedOpening(bank, widget.year, entries, years, observations);
        fields[bank.id] = TextEditingController(text: formatToman(value));
      }
      setState(() => loading = false);
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن مانده‌ها ناموفق بود.';
        });
    }
  }

  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> confirm() async {
    final values = <String, int>{};
    for (final e in fields.entries) {
      final value = parseTomanRial(e.value.text);
      if (value == null) {
        setState(() => error = 'مانده معتبر وارد کنید.');
        return;
      }
      values[e.key] = value;
    }
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('تأیید مانده‌های ابتدای سال؟'),
                content: const Text(
                    'مانده‌های تأییدشده مبنای محاسبه حساب‌های بانکی در این سال می‌شوند.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('تأیید'))
                ]));
    if (ok != true || !mounted) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final years = await FiscalStore().load();
      if (!years.any(
          (y) => y.id == widget.year.id && (!y.closed || !y.openingsConfirmed)))
        throw StateError('Year closed');
      await FiscalStore().save(years
          .map((y) => y.id == widget.year.id ? y.confirmOpenings(values) : y)
          .toList());
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          error = 'ذخیره مانده‌ها ناموفق بود.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('مانده ابتدای سال بانکی')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              const PocketPageBanner(
                title: 'مانده ابتدای سال',
                subtitle: 'مقادیر بانک‌ها را پیش از تأیید بررسی کنید.',
                icon: Icons.account_balance_rounded,
              ),
              Text(
                  'سال ${widget.year.name} · از ${formatJalali(widget.year.start)}'),
              const Text(
                  'مانده‌ها به تومان هستند. مقادیر پیشنهادی را با صورت‌حساب بانک بررسی و اصلاح کنید.'),
              const Text(
                  'برای داده واردشده، مانده پیشنهادی از مانده مشاهده‌شده و گردش ثبت‌شده محاسبه می‌شود و ممکن است نیاز به اصلاح داشته باشد.'),
              if (banks.isEmpty && error == null)
                const Text('حساب بانکی تعریف نشده است.'),
              for (final bank in banks)
                TextField(
                    controller: fields[bank.id],
                    keyboardType: const TextInputType.numberWithOptions(
                        signed: true, decimal: true),
                    decoration: InputDecoration(
                        labelText: bank.name, suffixText: 'تومان')),
              if (error != null) Text(error!),
              FilledButton(
                  onPressed: saving ||
                          fields.length != banks.length ||
                          error == 'خواندن مانده‌ها ناموفق بود.'
                      ? null
                      : confirm,
                  child: const Text('تأیید مانده‌های ابتدای سال')),
            ]));
}
