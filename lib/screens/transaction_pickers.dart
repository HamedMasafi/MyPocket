import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import 'account_avatar.dart';

String accountPath(FinanceAccount account, List<FinanceAccount> accounts) {
  final names = <String>[account.name];
  final seen = <String>{account.id};
  var parent = account.parentId;
  while (parent != null && seen.add(parent)) {
    final matches = accounts.where((a) => a.id == parent);
    if (matches.isEmpty) break;
    final a = matches.first;
    names.insert(0, a.name);
    parent = a.parentId;
  }
  return names.join(' / ');
}

class AccountPicker extends StatefulWidget {
  final List<FinanceAccount> accounts;
  final String? selected;
  final String title;
  final bool Function(FinanceAccount)? allowed;
  const AccountPicker(
      {super.key,
      required this.accounts,
      required this.selected,
      required this.title,
      this.allowed});
  @override
  State<AccountPicker> createState() => _AccountPickerState();
}

class _AccountPickerState extends State<AccountPicker> {
  String query = '';
  String normalize(String s) =>
      s.trim().toLowerCase().replaceAll('ي', 'ی').replaceAll('ك', 'ک');

  @override
  Widget build(BuildContext context) {
    final parents =
        widget.accounts.map((a) => a.parentId).whereType<String>().toSet();
    final term = normalize(query);
    final visible = widget.accounts
        .where((a) =>
            !parents.contains(a.id) &&
            (!a.isRoot || a.id == 'cash' || a.id == 'wallet') &&
            (widget.allowed?.call(a) ?? true) &&
            normalize(accountPath(a, widget.accounts)).contains(term))
        .toList();
    final included = <String>{};
    final byId = {for (final a in widget.accounts) a.id: a};
    for (final leaf in visible) {
      FinanceAccount? current = leaf;
      while (current != null && included.add(current.id)) {
        current = byId[current.parentId];
      }
    }
    final selectable = visible.map((a) => a.id).toSet();
    Widget node(FinanceAccount a, Set<String> ancestors) {
      final children = widget.accounts
          .where((c) =>
              c.parentId == a.id &&
              included.contains(c.id) &&
              !ancestors.contains(c.id))
          .toList();
      if (children.isEmpty && selectable.contains(a.id)) {
        return ListTile(
            leading: AccountAvatar(account: a),
            title: Text(a.name),
            trailing:
                widget.selected == a.id ? const Icon(Icons.check_circle) : null,
            onTap: () => Navigator.pop(context, a.id));
      }
      return ExpansionTile(
        key: ValueKey('${a.id}:$term'),
        initiallyExpanded: term.isNotEmpty ||
            (widget.selected != null &&
                accountPath(byId[widget.selected] ?? a, widget.accounts)
                    .startsWith(accountPath(a, widget.accounts))),
        leading: AccountAvatar(account: a),
        title: Text(a.name),
        childrenPadding: const EdgeInsetsDirectional.only(start: 16),
        children: [
          for (final child in children) node(child, {...ancestors, a.id})
        ],
      );
    }

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
          width: 440,
          height: 420,
          child: Column(children: [
            TextField(
                decoration: const InputDecoration(
                    hintText: 'فیلتر حساب‌ها', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => query = v)),
            const SizedBox(height: 8),
            Expanded(
                child: visible.isEmpty
                    ? const Center(child: Text('حسابی پیدا نشد'))
                    : ListView(children: [
                        for (final root in widget.accounts
                            .where((a) => a.isRoot && included.contains(a.id)))
                          node(root, {}),
                        for (final a in widget.accounts.where((a) =>
                            !a.isRoot &&
                            !byId.containsKey(a.parentId) &&
                            included.contains(a.id)))
                          node(a, {}),
                      ])),
          ])),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'))
      ],
    );
  }
}

class MembersPicker extends StatefulWidget {
  final List<FamilyMember> members;
  final Set<String> selected;
  const MembersPicker(
      {super.key, required this.members, required this.selected});
  @override
  State<MembersPicker> createState() => _MembersPickerState();
}

class _MembersPickerState extends State<MembersPicker> {
  late final Set<String> selected = {...widget.selected};
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('انتخاب اعضای خانواده'),
        content: SizedBox(
            width: 360,
            child: widget.members.isEmpty
                ? const Text('ابتدا از صفحهٔ اول اعضای خانواده را تعریف کنید.')
                : ListView(shrinkWrap: true, children: [
                    for (final member in widget.members)
                      CheckboxListTile(
                          title: Text(member.name),
                          value: selected.contains(member.id),
                          onChanged: (v) => setState(() {
                                if (v == true) {
                                  selected.add(member.id);
                                } else {
                                  selected.remove(member.id);
                                }
                              })),
                  ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('تأیید')),
        ],
      );
}

class JalaliTumbler extends StatefulWidget {
  final DateTime initial;
  const JalaliTumbler({super.key, required this.initial});
  @override
  State<JalaliTumbler> createState() => _JalaliTumblerState();
}

class _JalaliTumblerState extends State<JalaliTumbler> {
  late int year, month, day, hour, minute;
  static const firstYear = 1200;
  static const lastYear = 1600;
  static const months = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];
  @override
  void initState() {
    super.initState();
    final j = Jalali.fromDateTime(widget.initial);
    year = j.year.clamp(firstYear, lastYear);
    month = j.month;
    day = j.day;
    hour = widget.initial.hour;
    minute = widget.initial.minute;
  }

  int get days => Jalali(year, month, 1).monthLength;

  Widget wheel(String key, int index, int count, String Function(int) label,
          ValueChanged<int> changed) =>
      Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(key),
        SizedBox(
            height: 160,
            child: TumblerWheel(
              key: ValueKey(key + (key == 'روز' ? '-$year-$month' : '')),
              index: index,
              count: count,
              label: label,
              changed: changed,
            )),
      ]));

  void updateDate(VoidCallback change) {
    setState(() {
      change();
      if (day > days) day = days;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('تاریخ و زمان شمسی'),
        content: SizedBox(
            width: 460,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                wheel('روز', day - 1, days, (i) => '${i + 1}',
                    (i) => setState(() => day = i + 1)),
                wheel('ماه', month - 1, 12, (i) => months[i],
                    (i) => updateDate(() => month = i + 1)),
                wheel(
                    'سال',
                    year - firstYear,
                    lastYear - firstYear + 1,
                    (i) => (firstYear + i).toString(),
                    (i) => updateDate(() => year = firstYear + i)),
              ]),
              Row(children: [
                wheel('ساعت', hour, 24, (i) => i.toString().padLeft(2, '0'),
                    (i) => setState(() => hour = i)),
                wheel('دقیقه', minute, 60, (i) => i.toString().padLeft(2, '0'),
                    (i) => setState(() => minute = i)),
              ]),
            ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () {
                final g = Jalali(year, month, day).toDateTime();
                Navigator.pop(
                    context, DateTime(g.year, g.month, g.day, hour, minute));
              },
              child: const Text('تأیید')),
        ],
      );
}

class TumblerWheel extends StatefulWidget {
  final int index;
  final int count;
  final String Function(int) label;
  final ValueChanged<int> changed;
  const TumblerWheel(
      {super.key,
      required this.index,
      required this.count,
      required this.label,
      required this.changed});
  @override
  State<TumblerWheel> createState() => _TumblerWheelState();
}

class _TumblerWheelState extends State<TumblerWheel> {
  late final FixedExtentScrollController controller =
      FixedExtentScrollController(initialItem: widget.index);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPicker(
        itemExtent: 36,
        scrollController: controller,
        onSelectedItemChanged: widget.changed,
        children: [
          for (var i = 0; i < widget.count; i++)
            Center(child: Text(widget.label(i)))
        ],
      );
}

// Simple left-to-right calculator with immediate operations.
class AmountCalculator extends StatefulWidget {
  final int initial;
  const AmountCalculator({super.key, required this.initial});
  @override
  State<AmountCalculator> createState() => _AmountCalculatorState();
}

class _AmountCalculatorState extends State<AmountCalculator> {
  late String display = widget.initial.toString();
  double? accumulator;
  String? operation;
  bool fresh = true;
  String? error;

  void evaluate() {
    if (operation == null || accumulator == null) return;
    final n = double.tryParse(display) ?? 0;
    final a = accumulator!;
    if (operation == '÷' && n == 0) {
      error = 'تقسیم بر صفر ممکن نیست';
      return;
    }
    final result = switch (operation) {
      '+' => a + n,
      '−' => a - n,
      '×' => a * n,
      '÷' => a / n,
      _ => n,
    };
    if (!result.isFinite || result.abs() > 9007199254740991) {
      error = 'مبلغ بیش از حد بزرگ است';
      return;
    }
    display = result == result.truncateToDouble()
        ? result.toInt().toString()
        : result.toString();
    accumulator = null;
    operation = null;
    fresh = true;
  }

  void press(String key) {
    setState(() {
      error = null;
      if (key == 'C') {
        display = '0';
        accumulator = null;
        operation = null;
        fresh = true;
      } else if (key == '%') {
        final n = (double.tryParse(display) ?? 0) / 100;
        display = n.toString();
        fresh = false;
      } else if (key == '.') {
        if (fresh) {
          display = '0.';
          fresh = false;
        } else if (!display.contains('.')) {
          display += '.';
        }
      } else if (key == '⌫') {
        display =
            display.length > 1 ? display.substring(0, display.length - 1) : '0';
      } else if (key == '=') {
        evaluate();
      } else if (['+', '−', '×', '÷'].contains(key)) {
        if (operation != null && !fresh) evaluate();
        if (error != null) return;
        accumulator = double.tryParse(display) ?? 0;
        operation = key;
        fresh = true;
      } else {
        if (fresh || display == '0') {
          display = key;
        } else if (display.length < 16) {
          display += key;
        }
        fresh = false;
      }
    });
  }

  void accept() {
    setState(() {
      error = null;
      evaluate();
    });
    final n = double.tryParse(display);
    if (error == null &&
        n != null &&
        n.isFinite &&
        n >= 1 &&
        n <= 9007199254740991) {
      Navigator.pop(context, n.round());
    } else if (error == null) {
      setState(() => error = 'مبلغ باید مثبت باشد');
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('ماشین حساب · تومان',
                  textDirection: TextDirection.rtl),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(vertical: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (operation != null)
                        Text('${accumulator.toString()} $operation'),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(display,
                              style:
                                  Theme.of(context).textTheme.headlineMedium)),
                      if (error != null)
                        Text(error!, textDirection: TextDirection.rtl),
                    ]),
              ),
              for (final row in const [
                ['C', '⌫', '%', '÷'],
                ['7', '8', '9', '×'],
                ['4', '5', '6', '−'],
                ['1', '2', '3', '+'],
                ['0', '000', '.', '='],
              ])
                Row(children: [
                  for (final key in row)
                    Expanded(
                        child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: OutlinedButton(
                              onPressed: () {
                                if (key == '00') {
                                  press('0');
                                  press('0');
                                } else {
                                  press(key);
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(40, 48)),
                              child: Text(key,
                                  style: const TextStyle(fontSize: 20)),
                            ))),
                ]),
              const SizedBox(height: 8),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: accept,
                      child: const Text('تائید',
                          textDirection: TextDirection.rtl))),
            ]),
          ),
        ),
      );
}
