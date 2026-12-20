import 'package:flutter/material.dart';
import '../data/account_store.dart';
import '../models/finance_account.dart';

const accountIcons = <String, IconData>{
  'folder': Icons.folder_outlined,
  'expense': Icons.shopping_bag_outlined,
  'income': Icons.trending_up,
  'cash': Icons.payments_outlined,
  'bank': Icons.account_balance,
  'wallet': Icons.account_balance_wallet_outlined,
  'food': Icons.restaurant,
  'fish': Icons.set_meal,
  'car': Icons.directions_car,
  'home': Icons.home_outlined,
  'health': Icons.local_hospital_outlined,
  'work': Icons.work_outline,
  'card': Icons.credit_card,
  'school': Icons.school_outlined,
  'gift': Icons.card_giftcard,
  'travel': Icons.flight,
  'shopping': Icons.shopping_cart_outlined,
};

String normalizeAmount(String input) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var result = input.trim().replaceAll(',', '').replaceAll('٬', '');
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(fa[i], i.toString()).replaceAll(ar[i], i.toString());
  }
  return result;
}

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});
  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  final store = AccountStore();
  List<FinanceAccount> accounts = [];
  bool loading = true;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await store.load();
      if (mounted) setState(() { accounts = result; loading = false; error = null; });
    } catch (_) {
      if (mounted) setState(() { loading = false; error = 'خواندن حساب‌ها ناموفق بود'; });
    }
  }

  Future<void> save(List<FinanceAccount> next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await store.save(next);
      if (mounted) setState(() => accounts = next);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ذخیره حساب‌ها ناموفق بود')),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit({FinanceAccount? existing, String? parentId}) async {
    final result = await showDialog<FinanceAccount>(
      context: context,
      builder: (_) => AccountDialog(existing: existing, parentId: parentId),
    );
    if (!mounted || result == null) return;
    await save(existing == null ? [...accounts, result] :
      accounts.map((a) => a.id == existing.id ? result : a).toList());
  }

  Future<void> remove(FinanceAccount account) async {
    final ids = accountSubtree(accounts, account.id);
    final confirmed = await showDialog<bool>(
      context: context, builder: (context) => AlertDialog(
        title: const Text('حذف حساب؟'),
        content: Text(account.name + (ids.length > 1
            ? ' همراه زیرحساب‌ها حذف می‌شود.' : ' حذف می‌شود.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await save(accounts.where((a) => !ids.contains(a.id)).toList());
    }
  }

  Widget node(FinanceAccount account, int depth) {
    final children = accounts.where((a) => a.parentId == account.id).toList();
    final icon = Icon(accountIcons[account.icon] ?? Icons.folder_outlined);
    final actions = PopupMenuButton<String>(
      enabled: !busy,
      onSelected: (action) {
        if (action == 'edit') edit(existing: account);
        if (action == 'delete' && !account.isRoot) remove(account);
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'edit', child: Text('ویرایش')),
        if (!account.isRoot) const PopupMenuItem(value: 'delete', child: Text('حذف')),
      ],
    );
    final balance = Text(account.openingBalance.toString() + ' تومان');
    if (depth == 3) {
      return ListTile(leading: icon, title: Text(account.name),
        subtitle: balance, trailing: actions);
    }
    return ExpansionTile(
      key: PageStorageKey(account.id),
      leading: icon, title: Text(account.name), subtitle: balance,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        actions, const Icon(Icons.expand_more),
      ]),
      childrenPadding: const EdgeInsetsDirectional.only(start: 16),
      children: [
        for (final child in children) node(child, depth + 1),
        ListTile(
          leading: const Icon(Icons.add_circle_outline),
          title: const Text('افزودن زیرحساب'),
          enabled: !busy,
          onTap: busy ? null : () => edit(parentId: account.id),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مدیریت حساب‌ها')),
    body: loading ? const Center(child: CircularProgressIndicator()) :
      error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(error!), TextButton(onPressed: load, child: const Text('تلاش دوباره')),
      ])) : ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Padding(padding: EdgeInsets.all(8),
            child: Text('گروه را باز کنید و در انتهای آن زیرحساب بسازید.')),
          for (final root in accounts.where((a) => a.isRoot))
            Card(child: node(root, 1)),
        ],
      ),
  );
}

class AccountDialog extends StatefulWidget {
  final FinanceAccount? existing;
  final String? parentId;
  const AccountDialog({super.key, this.existing, this.parentId});
  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  late final TextEditingController name;
  late final TextEditingController balance;
  late String icon;
  late bool canPay;
  late bool canReceive;
  String? error;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    name = TextEditingController(text: a?.name ?? '');
    balance = TextEditingController(text: (a?.openingBalance ?? 0).toString());
    icon = a?.icon ?? 'folder';
    canPay = a?.canPay ?? false;
    canReceive = a?.canReceive ?? false;
  }

  @override
  void dispose() {
    name.dispose();
    balance.dispose();
    super.dispose();
  }

  Future<void> pickIcon() async {
    final result = await showModalBottomSheet<String>(
      context: context, builder: (context) => SafeArea(
        child: GridView.count(
          crossAxisCount: 4, shrinkWrap: true,
          children: [
            for (final entry in accountIcons.entries)
              IconButton(icon: Icon(entry.value), tooltip: entry.key,
                onPressed: () => Navigator.pop(context, entry.key)),
          ],
        ),
      ),
    );
    if (mounted && result != null) setState(() => icon = result);
  }

  void submit() {
    final amount = int.tryParse(normalizeAmount(balance.text));
    if (name.text.trim().isEmpty || amount == null) {
      setState(() => error = 'عنوان و ماندهٔ عددی را وارد کنید');
      return;
    }
    final a = widget.existing;
    Navigator.pop(context, FinanceAccount(
      id: a?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      parentId: a == null ? widget.parentId : a.parentId,
      name: a != null && a.isRoot ? a.name : name.text.trim(),
      openingBalance: amount, icon: icon, canPay: canPay, canReceive: canReceive,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'زیرحساب جدید' : 'ویرایش حساب'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: name, readOnly: widget.existing?.isRoot ?? false,
        decoration: const InputDecoration(labelText: 'عنوان')),
      TextField(controller: balance,
        keyboardType: const TextInputType.numberWithOptions(signed: true),
        decoration: const InputDecoration(labelText: 'مانده اولیه به تومان')),
      TextButton.icon(onPressed: pickIcon,
        icon: Icon(accountIcons[icon] ?? Icons.folder_outlined),
        label: const Text('انتخاب از گالری آیکون')),
      CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('امکان پرداخت'),
        value: canPay, onChanged: (v) => setState(() => canPay = v ?? false)),
      CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('امکان دریافت'),
        value: canReceive, onChanged: (v) => setState(() => canReceive = v ?? false)),
      if (error != null) Text(error!),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
      FilledButton(onPressed: submit, child: const Text('ذخیره')),
    ],
  );
}
