import 'package:material_ui/material_ui.dart';
import '../models/entry.dart';
import '../models/finance_account.dart';
import '../services/transaction_view.dart';
import 'account_avatar.dart';

extension TransactionFlowStyle on TransactionFlow {
  String get label => switch (this) {
        TransactionFlow.payment => 'پرداخت',
        TransactionFlow.receipt => 'دریافت',
        TransactionFlow.transfer => 'انتقال',
      };
  IconData get icon => switch (this) {
        TransactionFlow.payment => Icons.north_east,
        TransactionFlow.receipt => Icons.south_west,
        TransactionFlow.transfer => Icons.swap_horiz,
      };
  Color color(Brightness brightness) => switch (this) {
        TransactionFlow.payment => brightness == Brightness.dark
            ? const Color(0xffff8995)
            : const Color(0xffb52c40),
        TransactionFlow.receipt => brightness == Brightness.dark
            ? const Color(0xff69d6a0)
            : const Color(0xff147747),
        TransactionFlow.transfer => brightness == Brightness.dark
            ? const Color(0xff86b7ff)
            : const Color(0xff245fb4),
      };
}

class TransactionCard extends StatelessWidget {
  final Entry entry;
  final TransactionFlow flow;
  final Map<String, FinanceAccount> accounts;
  final VoidCallback onEdit, onDelete;
  const TransactionCard(
      {super.key,
      required this.entry,
      required this.flow,
      required this.accounts,
      required this.onEdit,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = flow.color(theme.brightness);
    final source = accounts[entry.sourceAccountId];
    final destination = accounts[entry.destinationAccountId];
    final primary = flow == TransactionFlow.receipt
        ? destination ?? source
        : source ?? destination;
    final time =
        '${entry.date.hour.toString().padLeft(2, '0')}:${entry.date.minute.toString().padLeft(2, '0')}';
    final amount = displayToman(entry.amountInRial);
    Widget money() => Text('$amount تومان',
        textDirection: TextDirection.rtl,
        style: theme.textTheme.titleLarge
            ?.copyWith(color: color, fontWeight: FontWeight.w700));
    Widget routeLine(String label, FinanceAccount? a) {
      if (a == null) return const SizedBox.shrink();
      return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Text('$label  ',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            Expanded(
                child: Text(a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall)),
          ]));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: color.withAlpha(195), width: 1.4)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: onEdit,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          DecoratedBox(
                              decoration: BoxDecoration(
                                  color: color.withAlpha(24),
                                  borderRadius: BorderRadius.circular(24)),
                              child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(flow.icon, size: 16, color: color),
                                        const SizedBox(width: 4),
                                        Text(flow.label,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                    color: color,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                      ]))),
                          const Spacer(),
                          Icon(Icons.schedule,
                              size: 15,
                              color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(persianDigits(time),
                              style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                          PopupMenuButton<String>(
                              tooltip: 'عملیات تراکنش',
                              onSelected: (v) {
                                if (v == 'edit') onEdit();
                                if (v == 'delete') onDelete();
                              },
                              itemBuilder: (_) => const [
                                    PopupMenuItem(
                                        value: 'edit', child: Text('ویرایش')),
                                    PopupMenuItem(
                                        value: 'delete', child: Text('حذف')),
                                  ]),
                        ]),
                        const SizedBox(height: 4),
                        LayoutBuilder(builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 520;
                          final title = Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                    width: 46,
                                    height: 46,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: color.withAlpha(20),
                                        borderRadius:
                                            BorderRadius.circular(14)),
                                    child: primary == null
                                        ? Icon(flow.icon, color: color)
                                        : AccountAvatar(account: primary)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(
                                          entry.category.isEmpty
                                              ? primary?.name ?? 'تراکنش'
                                              : entry.category,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w700)),
                                      if (entry.note.trim().isNotEmpty)
                                        Text(entry.note,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                    color: theme.colorScheme
                                                        .onSurfaceVariant)),
                                    ])),
                              ]);
                          if (wide)
                            return Row(children: [
                              Expanded(child: title),
                              const SizedBox(width: 16),
                              money()
                            ]);
                          return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                title,
                                const SizedBox(height: 12),
                                Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: money()),
                              ]);
                        }),
                        if (source != null || destination != null) ...[
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Divider(
                                  height: 1,
                                  color: theme.colorScheme.outlineVariant)),
                          routeLine('مبدأ', source),
                          routeLine('مقصد', destination),
                        ],
                      ])))),
    );
  }
}
