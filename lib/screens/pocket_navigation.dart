import 'package:flutter/material.dart';
import '../services/pocket_theme.dart';

enum PocketDestination {
  home('خانه', Icons.home_outlined, Icons.home_rounded),
  transactions(
      'تراکنش‌ها', Icons.receipt_long_outlined, Icons.receipt_long_rounded),
  settings('تنظیمات', Icons.settings_outlined, Icons.settings_rounded);

  final String label;
  final IconData icon, selectedIcon;
  const PocketDestination(this.label, this.icon, this.selectedIcon);
}

class PocketNavigation extends StatelessWidget {
  final PocketDestination selected;
  final ValueChanged<PocketDestination> onSelected;
  final VoidCallback? onAdd;
  final Widget child;
  const PocketNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onAdd,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 800;
          return Scaffold(
            body: desktop
                ? Row(children: [
                    SizedBox(
                        width: 232,
                        child: _Sidebar(
                            selected: selected,
                            onSelected: onSelected,
                            onAdd: onAdd)),
                    const VerticalDivider(width: 1),
                    Expanded(child: child),
                  ])
                : child,
            bottomNavigationBar: desktop
                ? null
                : SafeArea(
                    top: false,
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      child: SizedBox(
                        height: 72,
                        child: Row(children: [
                          Expanded(
                              child: Row(children: [
                            for (final item in [
                              PocketDestination.home,
                              PocketDestination.transactions
                            ])
                              Expanded(
                                  child: _MobileItem(
                                      item: item,
                                      selected: selected == item,
                                      onTap: () => onSelected(item))),
                          ])),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Tooltip(
                              message: 'ثبت تراکنش',
                              child: Material(
                                color: Theme.of(context).colorScheme.primary,
                                borderRadius: BorderRadius.circular(20),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: onAdd,
                                  child: SizedBox(
                                      width: 54,
                                      height: 54,
                                      child: Icon(Icons.add_rounded,
                                          size: 34,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimary)),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                              child: _MobileItem(
                                  item: PocketDestination.settings,
                                  selected:
                                      selected == PocketDestination.settings,
                                  onTap: () =>
                                      onSelected(PocketDestination.settings))),
                        ]),
                      ),
                    ),
                  ),
          );
        },
      );
}

class _MobileItem extends StatelessWidget {
  final PocketDestination item;
  final bool selected;
  final VoidCallback onTap;
  const _MobileItem(
      {required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: item.label,
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(selected ? item.selectedIcon : item.icon,
                color: selected ? colors.primary : colors.onSurfaceVariant),
            Text(item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color:
                          selected ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    )),
          ]),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final PocketDestination selected;
  final ValueChanged<PocketDestination> onSelected;
  final VoidCallback? onAdd;
  const _Sidebar(
      {required this.selected, required this.onSelected, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const PocketIcon(icon: Icons.account_balance_wallet_rounded),
          const SizedBox(width: 10),
          Expanded(
              child: Text('کیف پول من',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 32),
        for (final item in PocketDestination.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: selected == item
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                leading: Icon(selected == item ? item.selectedIcon : item.icon,
                    color: selected == item
                        ? theme.colorScheme.onPrimaryContainer
                        : null),
                title: Text(item.label,
                    style: TextStyle(
                        fontWeight: selected == item
                            ? FontWeight.w700
                            : FontWeight.w400)),
                selected: selected == item,
                onTap: () => onSelected(item),
              ),
            ),
          ),
        const SizedBox(height: 20),
        FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: const Text('ثبت تراکنش')),
      ]),
    ));
  }
}
