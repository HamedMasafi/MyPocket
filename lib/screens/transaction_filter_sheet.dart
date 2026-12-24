import 'package:material_ui/material_ui.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import '../services/money_input.dart';
import '../services/persian_calendar.dart';
import '../services/transaction_view.dart';
import 'transaction_pickers.dart';

class TransactionFilterSheet extends StatefulWidget {
  final TransactionFilters initial;
  final List<FinanceAccount> accounts;
  final List<FamilyMember> members;
  const TransactionFilterSheet(
      {super.key,
      required this.initial,
      required this.accounts,
      required this.members});
  @override
  State<TransactionFilterSheet> createState() => _TransactionFilterSheetState();
}

class _TransactionFilterSheetState extends State<TransactionFilterSheet> {
  late DateTime? start = widget.initial.start, end = widget.initial.end;
  late String? source = widget.initial.source,
      destination = widget.initial.destination,
      member = widget.initial.member;
  late final min = TextEditingController(
      text: widget.initial.minRial == null
          ? ''
          : formatToman(widget.initial.minRial!));
  late final max = TextEditingController(
      text: widget.initial.maxRial == null
          ? ''
          : formatToman(widget.initial.maxRial!));
  String? error;

  @override
  void dispose() {
    min.dispose();
    max.dispose();
    super.dispose();
  }

  Future<void> pickDate(bool first) async {
    final now = DateTime.now();
    final defaultDate = first
        ? DateTime(now.year, now.month, now.day)
        : DateTime(now.year, now.month, now.day, 23, 59, 59);
    final date = await showDialog<DateTime>(
        context: context,
        builder: (_) =>
            JalaliTumbler(initial: (first ? start : end) ?? defaultDate));
    if (date != null && mounted)
      setState(() {
        if (first) {
          start = date;
        } else {
          end = DateTime(
              date.year, date.month, date.day, date.hour, date.minute, 59);
        }
      });
  }

  Future<void> pickAccount(bool first) async {
    final id = await showDialog<String>(
        context: context,
        builder: (_) => AccountPicker(
            accounts: widget.accounts,
            selected: first ? source : destination,
            title: first ? 'انتخاب حساب مبدأ' : 'انتخاب حساب مقصد'));
    if (id != null && mounted)
      setState(() {
        if (first) {
          source = id;
        } else {
          destination = id;
        }
      });
  }

  String accountName(String? id) {
    final found = widget.accounts.where((a) => a.id == id);
    return found.isEmpty
        ? 'همه حساب‌ها'
        : accountPath(found.first, widget.accounts);
  }

  void clear() => setState(() {
        start = end = null;
        source = destination = member = null;
        min.clear();
        max.clear();
        error = null;
      });

  void apply() {
    final low = min.text.trim().isEmpty ? null : parseTomanRial(min.text);
    final high = max.text.trim().isEmpty ? null : parseTomanRial(max.text);
    if ((min.text.trim().isNotEmpty && (low == null || low < 0)) ||
        (max.text.trim().isNotEmpty && (high == null || high < 0)) ||
        (low != null && high != null && low > high) ||
        (start != null && end != null && start!.isAfter(end!))) {
      setState(() => error =
          'بازه تاریخ یا مبلغ معتبر نیست. حداقل باید از حداکثر کمتر باشد.');
      return;
    }
    Navigator.pop(
        context,
        TransactionFilters(
            start: start,
            end: end,
            source: source,
            destination: destination,
            member: member,
            minRial: low,
            maxRial: high));
  }

  Widget selection(String label, String value, IconData icon, VoidCallback tap,
          VoidCallback? reset) =>
      ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(label),
          subtitle: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: tap,
          trailing: reset == null
              ? const Icon(Icons.arrow_forward)
              : IconButton(
                  tooltip: 'پاک کردن',
                  onPressed: reset,
                  icon: const Icon(Icons.close)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
        child: Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SingleChildScrollView(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                              child: Container(
                                  width: 38,
                                  height: 4,
                                  decoration: BoxDecoration(
                                      color: theme.colorScheme.outlineVariant,
                                      borderRadius: BorderRadius.circular(4)))),
                          const SizedBox(height: 16),
                          Row(children: [
                            Expanded(
                                child: Text('فیلتر تراکنش‌ها',
                                    style: theme.textTheme.titleLarge)),
                            TextButton(
                                onPressed: clear,
                                child: const Text('پاک کردن')),
                          ]),
                          const Divider(),
                          selection(
                              'از تاریخ',
                              start == null
                                  ? 'بدون محدودیت'
                                  : formatJalali(start!),
                              Icons.calendar_today_outlined,
                              () => pickDate(true),
                              start == null
                                  ? null
                                  : () => setState(() => start = null)),
                          selection(
                              'تا تاریخ',
                              end == null ? 'بدون محدودیت' : formatJalali(end!),
                              Icons.event_outlined,
                              () => pickDate(false),
                              end == null
                                  ? null
                                  : () => setState(() => end = null)),
                          const Divider(),
                          selection(
                              'حساب مبدأ',
                              accountName(source),
                              Icons.north_east,
                              () => pickAccount(true),
                              source == null
                                  ? null
                                  : () => setState(() => source = null)),
                          selection(
                              'حساب مقصد',
                              accountName(destination),
                              Icons.south_west,
                              () => pickAccount(false),
                              destination == null
                                  ? null
                                  : () => setState(() => destination = null)),
                          DropdownButtonFormField<String>(
                              key: ValueKey(member),
                              initialValue: member,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'عضو خانواده',
                                  border: OutlineInputBorder()),
                              items: [
                                const DropdownMenuItem<String>(
                                    value: null, child: Text('همه اعضا')),
                                for (final m in widget.members)
                                  DropdownMenuItem(
                                      value: m.id, child: Text(m.name))
                              ],
                              onChanged: (v) => setState(() => member = v)),
                          const SizedBox(height: 16),
                          Text('بازه مبلغ به تومان',
                              style: theme.textTheme.titleSmall),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                                child: TextField(
                                    controller: min,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: const InputDecoration(
                                        labelText: 'حداقل',
                                        border: OutlineInputBorder()))),
                            const SizedBox(width: 12),
                            Expanded(
                                child: TextField(
                                    controller: max,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    decoration: const InputDecoration(
                                        labelText: 'حداکثر',
                                        border: OutlineInputBorder()))),
                          ]),
                          if (error != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(error!,
                                    style: TextStyle(
                                        color: theme.colorScheme.error))),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                              onPressed: apply,
                              icon: const Icon(Icons.filter_alt_outlined),
                              label: const Text('نمایش نتایج')),
                        ])))));
  }
}
