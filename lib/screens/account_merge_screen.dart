import 'package:material_ui/material_ui.dart';
import '../data/account_store.dart';
import '../models/finance_account.dart';
import '../services/account_merge.dart';
import 'transaction_pickers.dart';

class AccountMergeScreen extends StatefulWidget {
  const AccountMergeScreen({super.key});
  @override
  State<AccountMergeScreen> createState() => _AccountMergeScreenState();
}

class _AccountMergeScreenState extends State<AccountMergeScreen> {
  List<FinanceAccount> accounts = [];
  String? source, destination, error;
  bool busy = true;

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
          busy = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'خواندن حساب‌ها ناموفق بود.';
        });
    }
  }

  Future<void> pick(bool first) async {
    final id = await showDialog<String>(
        context: context,
        builder: (_) => AccountPicker(
              accounts: accounts,
              selected: first ? source : destination,
              title: first ? 'حساب مبدأ' : 'حساب مقصد',
              allowed: (a) =>
                  !a.isRoot && a.id != (first ? destination : source),
            ));
    if (mounted && id != null)
      setState(() {
        if (first) {
          source = id;
        } else {
          destination = id;
        }
        error = null;
      });
  }

  String label(String? id) {
    final a = accounts.where((a) => a.id == id).firstOrNull;
    return a == null ? 'انتخاب حساب' : accountPath(a, accounts);
  }

  Future<void> merge() async {
    if (source == null || destination == null) return;
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('ترکیب حساب‌ها؟'),
              content: Text(
                  'تراکنش‌ها و ماندهٔ «${label(source)}» به «${label(destination)}» منتقل و حساب مبدأ حذف می‌شود. مانده‌های واقعی قبلی بایگانی می‌شوند.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('انصراف')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('ترکیب')),
              ],
            ));
    if (ok != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await AccountMerge().merge(source!, destination!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e is StateError
              ? e.message.toString()
              : 'ترکیب حساب‌ها ناموفق بود.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ترکیب حساب‌ها')),
        body: busy
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final first in [true, false])
                    Card(
                        child: ListTile(
                      title: Text(first ? 'حساب مبدأ' : 'حساب مقصد'),
                      subtitle: Text(label(first ? source : destination)),
                      leading:
                          Icon(first ? Icons.call_made : Icons.call_received),
                      onTap: () => pick(first),
                    )),
                  if (error != null)
                    Padding(
                        padding: const EdgeInsets.all(12), child: Text(error!)),
                  FilledButton.icon(
                      onPressed:
                          source == null || destination == null ? null : merge,
                      icon: const Icon(Icons.merge_type),
                      label: const Text('ترکیب حساب‌ها')),
                ],
              ),
      );
}
