import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/finance_account.dart';
import '../services/pocket_theme.dart';
import '../services/transaction_view.dart';
import 'account_avatar.dart';
import 'share_chart.dart';

class DashboardView extends StatelessWidget {
  final int income, expense;
  final List<MapEntry<String, int>> groups;
  final Map<String, String> names;
  final List<FinanceAccount> banks;
  final Map<String, int> balances;
  final bool weekly, smsPermission, smsSupported;
  final int? pendingSms, pendingSmsToday;
  final ValueChanged<bool> onPeriodChanged;
  final VoidCallback onTransactions;
  final Future<void> Function() onRefresh;
  final VoidCallback? onSms;

  const DashboardView({
    super.key,
    required this.income,
    required this.expense,
    required this.groups,
    required this.names,
    required this.banks,
    required this.balances,
    required this.weekly,
    required this.smsPermission,
    this.smsSupported = true,
    required this.pendingSms,
    this.pendingSmsToday,
    required this.onPeriodChanged,
    required this.onTransactions,
    required this.onRefresh,
    required this.onSms,
  });

  String money(int amount) => '${displayToman(amount)} تومان';

  Widget section(BuildContext context, Widget child) => Card(
        margin: EdgeInsets.zero,
        child: Padding(padding: const EdgeInsets.all(20), child: child),
      );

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
            PocketSectionTitle(
                title: 'جزئیات هزینه‌ها', icon: Icons.donut_large_rounded),
            const SizedBox(height: 12),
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
            const PocketSectionTitle(
                title: 'حساب‌های بانکی', icon: Icons.account_balance_rounded),
            const SizedBox(height: 12),
            if (banks.isEmpty)
              Text('هنوز حساب بانکی تعریف نشده است.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            for (final bank in banks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: AccountAvatar(account: bank),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bank.name,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(money(balances[bank.id] ?? 0),
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  )),
                ]),
              ),
            const SizedBox(height: 12),
            ShareChart(
              title: 'سهم مانده بانک‌ها',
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
            const PocketSectionTitle(
                title: 'پیامک‌های بانکی', icon: Icons.sms_rounded),
            const SizedBox(height: 12),
            if (smsSupported && smsPermission)
              Row(children: [
                metric('کل پردازش‌نشده', pendingSms),
                const SizedBox(width: 10),
                metric('امروز', pendingSmsToday),
              ])
            else
              Text(
                  smsSupported
                      ? 'برای شمارش پیامک‌ها، مجوز خواندن پیامک را در صفحه پردازش بدهید.'
                      : 'شمارش خودکار پیامک‌های دستگاه در دسکتاپ در دسترس نیست.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: onSms,
                icon: const Icon(Icons.arrow_back_rounded),
                label:
                    Text(smsSupported ? 'پردازش پیامک‌ها' : 'بررسی دستی پیامک'),
              ),
            ),
          ],
        ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shortcuts =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const PocketIcon(icon: Icons.receipt_long_rounded),
          title: const Text('تراکنش‌ها'),
          subtitle: const Text('گردش حساب‌ها و فیلتر پیشرفته'),
          trailing: const Icon(Icons.chevron_left_rounded),
          onTap: onTransactions,
        ),
      ),
    ]);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MonthOverview(
                      income: money(income), expense: money(expense)),
                  if (onSms != null) ...[
                    const SizedBox(height: 16),
                    smsCard(context),
                  ],
                  const SizedBox(height: 20),
                  LayoutBuilder(builder: (context, constraints) {
                    if (constraints.maxWidth >= 700) {
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: expenses(context)),
                            const SizedBox(width: 16),
                            Expanded(child: bankList(context)),
                          ]);
                    }
                    return Column(children: [
                      expenses(context),
                      const SizedBox(height: 16),
                      bankList(context),
                    ]);
                  }),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10, right: 4),
                    child: Text('دسترسی سریع',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  shortcuts,
                ]),
          )),
        ],
      ),
    );
  }
}

class _MonthOverview extends StatelessWidget {
  final String income, expense;
  const _MonthOverview({required this.income, required this.expense});

  @override
  Widget build(BuildContext context) {
    Widget metric(String label, String value, IconData icon, Color accent) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: accent),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(color: Color(0xffe3dffb), fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700)),
        ]);

    return ClipRRect(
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
                    const SizedBox(height: 22),
                    LayoutBuilder(builder: (context, constraints) {
                      final a = metric('درآمد', income,
                          Icons.south_west_rounded, PocketTheme.mint);
                      final b = metric('هزینه', expense,
                          Icons.north_east_rounded, const Color(0xffffb1b8));
                      if (constraints.maxWidth < 360) {
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              a,
                              const SizedBox(height: 14),
                              b,
                            ]);
                      }
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: a),
                            Container(
                                width: 1,
                                height: 48,
                                color: Colors.white.withAlpha(60)),
                            const SizedBox(width: 20),
                            Expanded(child: b),
                          ]);
                    }),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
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
