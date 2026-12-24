import 'dart:math' as math;
import '../services/dashboard.dart' show jalaliMonthLabel, sameJalaliMonth;
import 'package:material_ui/material_ui.dart';
import '../models/finance_account.dart';
import '../services/pocket_theme.dart';
import '../services/transaction_view.dart';
import 'account_avatar.dart';
import 'share_chart.dart';
import '../services/home_layout.dart';
import 'home_layout_screen.dart';
import '../models/entry.dart';

class DashboardView extends StatelessWidget {
  final int income, expense;
  final DateTime? selectedMonth;
  final ValueChanged<int>? onMonthChanged;
  final List<MapEntry<String, int>> groups;
  final Map<String, String> names;
  final List<FinanceAccount> banks;
  final Map<String, int> balances;
  final bool weekly, smsSupported;
  final int? storedSms, storedSmsToday;
  final ValueChanged<bool> onPeriodChanged;
  final VoidCallback onTransactions;
  final Future<void> Function() onRefresh;
  final VoidCallback? onSms;
  final void Function(EntryKind kind, String bankId)? onBankAction;

  const DashboardView({
    super.key,
    this.selectedMonth,
    this.onMonthChanged,
    required this.income,
    required this.expense,
    required this.groups,
    required this.names,
    required this.banks,
    required this.balances,
    required this.weekly,
    this.smsSupported = true,
    required this.storedSms,
    this.storedSmsToday,
    required this.onPeriodChanged,
    required this.onTransactions,
    required this.onRefresh,
    required this.onSms,
    this.onBankAction,
  });

  String money(int amount) => '${displayToman(amount)} تومان';

  Widget section(BuildContext context, Widget child) =>
      Padding(padding: const EdgeInsets.all(16), child: child);

  Widget periodButton(bool value, String label) => ChoiceChip(
        label: Text(label),
        selected: weekly == value,
        onSelected: (_) => onPeriodChanged(value),
        showCheckmark: false,
      );

  Widget expenses(BuildContext context) {
    final theme = Theme.of(context);
    final maxAmount = groups.isEmpty ? 1 : math.max(1, groups.first.value);
    return section(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 8, children: [
              periodButton(true, 'این هفته'),
              periodButton(false, 'این ماه'),
            ]),
            const SizedBox(height: 12),
            if (groups.isEmpty)
              Text('هزینه‌ای در این بازه ثبت نشده است.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            for (final group in groups)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Text(names[group.key] ?? group.key,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge)),
                    const SizedBox(width: 8),
                    Flexible(
                        child: Text(money(group.value),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700))),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (group.value / maxAmount).clamp(0.0, 1.0),
                      minHeight: 5,
                      color: theme.colorScheme.primary,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ]),
              ),
            const SizedBox(height: 12),
            ShareChart(
              compact: true,
              title:
                  weekly ? 'سهم هزینه‌های این هفته' : 'سهم هزینه‌های این ماه',
              items: [
                for (final group in groups)
                  (names[group.key] ?? group.key, group.value),
              ],
            ),
          ],
        ));
  }

  Widget bankList(BuildContext context) {
    final theme = Theme.of(context);
    return section(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (banks.isEmpty)
              Text('هنوز حساب بانکی تعریف نشده است.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            _BankRows(
                banks: banks,
                balances: balances,
                money: money,
                onAction: onBankAction),
            const SizedBox(height: 12),
            ShareChart(
              compact: true,
              title: '',
              items: [
                for (final bank in banks) (bank.name, balances[bank.id] ?? 0),
              ],
              showExcluded: true,
            ),
          ],
        ));
  }

  Widget smsCard(BuildContext context) {
    final theme = Theme.of(context);
    String count(int? value) => value == null ? '—' : displayToman(value * 10);
    Widget metric(String label, int? value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(count(value),
                  style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary)),
            ]),
          ),
        );
    return section(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (smsSupported)
              Row(children: [
                metric('کل پیامک‌های ذخیره‌شده', storedSms),
                const SizedBox(width: 10),
                metric('امروز', storedSmsToday),
              ])
            else
              Text(
                  'شمارش پیامک‌های ذخیره‌شده روی دستگاه در دسکتاپ در دسترس نیست.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            if (smsSupported) ...[
              const SizedBox(height: 8),
              Text(
                  'شمارش از پایگاه داده برنامه است؛ برای افزودن پیامک‌های جدید، صفحه پردازش را باز کنید.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: onSms,
                icon: const Icon(Icons.sms_rounded),
                label:
                    Text(smsSupported ? 'پردازش پیامک‌ها' : 'بررسی دستی پیامک'),
              ),
            ),
          ],
        ));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ValueListenableBuilder<List<String>>(
              valueListenable: HomeLayout.order,
              builder: (context, order, _) =>
                  ValueListenableBuilder<Set<String>>(
                valueListenable: HomeLayout.hidden,
                builder: (context, hidden, _) =>
                    ValueListenableBuilder<Set<String>>(
                  valueListenable: HomeLayout.collapsed,
                  builder: (context, collapsed, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _MonthOverview(
                          income: money(income),
                          expense: money(expense),
                          incomeRial: income,
                          expenseRial: expense,
                          month: selectedMonth ?? DateTime.now(),
                          onMonthChanged: onMonthChanged),
                      const SizedBox(height: 16),
                      for (final id in order)
                        if (id != 'overview' &&
                            !hidden.contains(id) &&
                            (id != 'sms' || onSms != null))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _HomePanel(
                              id: id,
                              collapsed: collapsed.contains(id),
                              child: switch (id) {
                                'sms' => smsCard(context),
                                'expenses' => expenses(context),
                                'banks' => bankList(context),
                                _ => const SizedBox.shrink(),
                              },
                            ),
                          ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const HomeLayoutScreen())),
                        icon: const Icon(Icons.dashboard_customize_rounded),
                        label: const Text('ویرایش صفحه اصلی'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )),
        ],
      ),
    );
  }
}

class _MonthOverview extends StatelessWidget {
  final String income, expense;
  final int incomeRial, expenseRial;
  final DateTime month;
  final ValueChanged<int>? onMonthChanged;
  const _MonthOverview(
      {required this.income,
      required this.expense,
      required this.incomeRial,
      required this.expenseRial,
      required this.month,
      this.onMonthChanged});

  @override
  Widget build(BuildContext context) {
    Widget metric(String label, String value, IconData icon, Color accent) =>
        Row(children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(color: Color(0xffe3dffb), fontSize: 13)),
          const SizedBox(width: 8),
          Expanded(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(value,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700)))),
        ]);
    Widget compactMetric(
            String label, String value, IconData icon, Color accent) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(color: Color(0xffe3dffb), fontSize: 13)),
          ]),
          const SizedBox(height: 4),
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700))),
        ]);

    final overview = ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: CustomPaint(
        painter: _OverviewPattern(),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xff30266d), Color(0xff5146b9), Color(0xff346e86)],
            ),
          ),
          child: CustomPaint(
            foregroundPainter: _OverviewPattern(),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                            color: Colors.white.withAlpha(35),
                            borderRadius: BorderRadius.circular(13)),
                        child: const Icon(Icons.insights_rounded,
                            color: Colors.white, size: 23),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                          child: Text('درآمد و هزینه ماه',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700))),
                    ]),
                    const SizedBox(height: 18),
                    LayoutBuilder(builder: (context, constraints) {
                      final a = metric('درآمد', income,
                          Icons.south_west_rounded, PocketTheme.mint);
                      final b = metric('هزینه', expense,
                          Icons.north_east_rounded, const Color(0xffffb1b8));
                      final gauge = _IncomeExpenseGauge(
                          income: incomeRial, expense: expenseRial);
                      final stats = constraints.maxWidth < 440
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                  compactMetric(
                                      'درآمد',
                                      income,
                                      Icons.south_west_rounded,
                                      PocketTheme.mint),
                                  const SizedBox(height: 14),
                                  compactMetric(
                                      'هزینه',
                                      expense,
                                      Icons.north_east_rounded,
                                      const Color(0xffffb1b8)),
                                ])
                          : Row(children: [
                              Expanded(child: a),
                              Container(
                                  width: 1,
                                  height: 48,
                                  color: Colors.white.withAlpha(60)),
                              const SizedBox(width: 16),
                              Expanded(child: b),
                            ]);
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: stats),
                            const SizedBox(width: 12),
                            gauge,
                          ]);
                    }),
                  ]),
            ),
          ),
        ),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconButton(
            tooltip: 'ماه قبل',
            onPressed:
                onMonthChanged == null ? null : () => onMonthChanged!(-1),
            icon: const Icon(Icons.arrow_back_rounded)),
        Expanded(
            child: Text(jalaliMonthLabel(month),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium)),
        IconButton(
            tooltip: 'ماه بعد',
            onPressed:
                onMonthChanged == null || sameJalaliMonth(month, DateTime.now())
                    ? null
                    : () => onMonthChanged!(1),
            icon: const Icon(Icons.arrow_forward_rounded)),
      ]),
      overview,
    ]);
  }
}

class _IncomeExpenseGauge extends StatelessWidget {
  final int income, expense;
  const _IncomeExpenseGauge({required this.income, required this.expense});
  @override
  Widget build(BuildContext context) {
    final total = income + expense;
    final share = total <= 0 ? null : (income / total).clamp(0.0, 1.0);
    final ratio = expense > 0
        ? persianDigits((income / expense).toStringAsFixed(2))
            .replaceAll('.', '٫')
        : null;
    return SizedBox(
        width: 112,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: 100,
              height: 100,
              child: CustomPaint(painter: _GaugePainter(share))),
          Text(
              total <= 0
                  ? 'بدون گردش'
                  : ratio == null
                      ? 'بدون هزینه'
                      : '$ratio برابر',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700)),
        ]));
  }
}

class _GaugePainter extends CustomPainter {
  final double? share;
  const _GaugePainter(this.share);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(12, size.height / 2);
    final radius = math.min(size.width - 22, size.height / 2 - 12);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    const colors = [Color(0xffef6876), Color(0xffffb454), Color(0xff52ce98)];
    for (var i = 0; i < 3; i++) {
      paint.color = share == null ? const Color(0xff777591) : colors[i];
      canvas.drawArc(rect, -math.pi / 2 + i * math.pi / 3 + .03,
          math.pi / 3 - .06, false, paint);
    }
    if (share != null) {
      final angle = -math.pi / 2 + share! * math.pi;
      final tip =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 12);
      canvas.drawLine(
          center,
          tip,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round);
      canvas.drawCircle(center, 5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.share != share;
}

class _OverviewPattern extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withAlpha(17)
      ..strokeWidth = 1;
    final center = Offset(20, size.height * .2);
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(center, 35.0 + i * 19, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HomePanel extends StatelessWidget {
  final String id;
  final bool collapsed;
  final Widget child;
  const _HomePanel(
      {required this.id, required this.collapsed, required this.child});
  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => HomeLayout.toggle(id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                  mainAxisAlignment: collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    Icon(
                      switch (id) {
                        'sms' => Icons.sms_rounded,
                        'expenses' => Icons.donut_large_rounded,
                        'banks' => Icons.account_balance_rounded,
                        _ => Icons.dashboard_rounded,
                      },
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    if (collapsed)
                      Flexible(
                          child: Text(HomeLayout.labels[id]!,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700)))
                    else
                      Expanded(
                          child: Text(HomeLayout.labels[id]!,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700))),
                    Icon(collapsed
                        ? Icons.expand_more_rounded
                        : Icons.expand_less_rounded),
                  ]),
            ),
          ),
          if (!collapsed) child,
        ]),
      );
}

class _BankRows extends StatefulWidget {
  final List<FinanceAccount> banks;
  final Map<String, int> balances;
  final String Function(int) money;
  final void Function(EntryKind, String)? onAction;
  const _BankRows(
      {required this.banks,
      required this.balances,
      required this.money,
      required this.onAction});
  @override
  State<_BankRows> createState() => _BankRowsState();
}

class _BankRowsState extends State<_BankRows> {
  String? expanded;
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final bank in widget.banks)
          Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AccountAvatar(account: bank),
              title: Text(bank.name),
              subtitle: Text(bank.accountNumber ?? 'شماره حساب ثبت نشده'),
              trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(widget.money(widget.balances[bank.id] ?? 0),
                        style: Theme.of(context).textTheme.labelLarge),
                    Icon(
                        expanded == bank.id
                            ? Icons.expand_less
                            : Icons.expand_more,
                        size: 18),
                  ]),
              onTap: () => setState(
                  () => expanded = expanded == bank.id ? null : bank.id),
            ),
            if (expanded == bank.id)
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final action in const [
                  (EntryKind.income, 'دریافت', Icons.south_west_rounded),
                  (EntryKind.expense, 'پرداخت', Icons.north_east_rounded),
                  (EntryKind.transfer, 'انتقال', Icons.swap_horiz_rounded),
                ])
                  OutlinedButton.icon(
                      onPressed: widget.onAction == null
                          ? null
                          : () => widget.onAction!(action.$1, bank.id),
                      icon: Icon(action.$3),
                      label: Text(action.$2)),
              ]),
          ]),
      ]);
}
