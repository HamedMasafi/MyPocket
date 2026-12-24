import '../services/account_merge.dart';
import 'account_merge_screen.dart';
import '../services/pocket_theme.dart';
import 'package:material_ui/material_ui.dart';
import '../data/account_store.dart';
import '../models/finance_account.dart';
import 'account_avatar.dart';
import 'accounts_screen.dart';

class SpecialAccountsScreen extends StatefulWidget {
  final AccountDetailsKind kind;
  const SpecialAccountsScreen({super.key, required this.kind});
  @override
  State<SpecialAccountsScreen> createState() => _SpecialAccountsScreenState();
}

class _SpecialAccountsScreenState extends State<SpecialAccountsScreen> {
  List<FinanceAccount> accounts = [];
  bool loading = true;
  String? error;
  String get root => widget.kind == AccountDetailsKind.bank ? 'bank' : 'people';
  String get title =>
      widget.kind == AccountDetailsKind.bank ? 'حساب‌های بانکی' : 'حساب اشخاص';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await AccountStore().load();
      if (mounted)
        setState(() {
          accounts = result;
          loading = false;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن حساب‌ها ناموفق بود';
        });
    }
  }

  Future<void> edit([FinanceAccount? existing]) async {
    final result = await showDialog<FinanceAccount>(
        context: context,
        builder: (_) => AccountDialog(
            existing: existing, parentId: root, initialKind: widget.kind));
    if (!mounted || result == null) return;
    await save(existing == null
        ? [...accounts, result]
        : accounts.map((a) => a.id == existing.id ? result : a).toList());
  }

  Future<void> save(List<FinanceAccount> next) async {
    try {
      await AccountStore().save(next);
      if (mounted) setState(() => accounts = next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ذخیره حساب ناموفق بود')));
    }
  }

  Future<void> remove(FinanceAccount a) async {
    try {
      if (!await AccountMerge().canDelete({a.id})) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'حساب دارای تراکنش یا مانده ثبت‌شده است. از ترکیب حساب‌ها استفاده کنید.')));
        return;
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('بررسی حساب ناموفق بود.')));
      return;
    }
    if (!mounted) return;
    final ok = await confirmAccountDelete(context, a.name, false);
    if (mounted && ok) await save(accounts.where((x) => x.id != a.id).toList());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title), actions: [
          PopupMenuButton<String>(
            onSelected: (_) async {
              final changed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                      builder: (_) => const AccountMergeScreen()));
              if (changed == true && mounted) await load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'merge', child: Text('ترکیب حساب‌ها'))
            ],
          ),
        ]),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: loading || error != null ? null : () => edit(),
            icon: const Icon(Icons.add),
            label: const Text('حساب جدید')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: TextButton(onPressed: load, child: Text(error!)))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    PocketPageBanner(
                      title: title,
                      subtitle: 'حساب‌ها را مشاهده و ویرایش کنید.',
                      icon: widget.kind == AccountDetailsKind.bank
                          ? Icons.account_balance_rounded
                          : Icons.person_rounded,
                    ),
                    if (!accounts.any((a) => a.parentId == root))
                      const Text('هنوز حسابی تعریف نشده است.'),
                    for (final a in accounts.where((a) => a.parentId == root))
                      Card(
                          child: ListTile(
                              leading: AccountAvatar(account: a),
                              title: Text(a.name),
                              subtitle:
                                  Text(a.openingBalance.toString() + ' تومان'),
                              trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'edit') edit(a);
                                    if (v == 'delete') remove(a);
                                  },
                                  itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: 'edit',
                                            child: Text('ویرایش')),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text('حذف')),
                                      ]))),
                  ]),
      );
}
