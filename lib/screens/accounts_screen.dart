import '../services/account_merge.dart';
import 'account_merge_screen.dart';
import '../services/pocket_theme.dart';
import '../services/ids.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../data/account_store.dart';
import '../models/finance_account.dart';
import '../services/bank_catalog.dart';
import 'account_avatar.dart';
export 'account_avatar.dart' show accountIcons;

String normalizeAmount(String input) {
  const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
  var result = input.trim().replaceAll(',', '').replaceAll('٬', '');
  for (var i = 0; i < 10; i++) {
    result =
        result.replaceAll(fa[i], i.toString()).replaceAll(ar[i], i.toString());
  }
  return result;
}

String cardDigits(String input) =>
    normalizeAmount(input).replaceAll(RegExp(r'[^0-9]'), '');
String formatCard(String input) {
  final n = cardDigits(input);
  return [
    for (var i = 0; i < n.length; i += 4)
      n.substring(i, i + 4 > n.length ? n.length : i + 4)
  ].join(' ');
}

class CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = cardDigits(newValue.text);
    if (digits.length > 16) digits = digits.substring(0, 16);
    final text = formatCard(digits);
    return TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});
  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  List<FinanceAccount> accounts = [];
  bool loading = true;
  String? error;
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

  Future<void> edit({FinanceAccount? existing, String? parentId}) async {
    final result = await showDialog<FinanceAccount>(
        context: context,
        builder: (_) => AccountDialog(existing: existing, parentId: parentId));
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
    final ids = accountSubtree(accounts, a.id);
    try {
      if (!await AccountMerge().canDelete(ids)) {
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
    final ok = await confirmAccountDelete(context, a.name, ids.length > 1);
    if (mounted && ok)
      await save(accounts.where((x) => !ids.contains(x.id)).toList());
  }

  Widget node(FinanceAccount a, int depth) {
    final children = accounts.where((x) => x.parentId == a.id).toList();
    final actions = PopupMenuButton<String>(
        onSelected: (v) {
          if (v == 'edit') edit(existing: a);
          if (v == 'delete') remove(a);
        },
        itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('ویرایش')),
              if (!a.isRoot)
                const PopupMenuItem(value: 'delete', child: Text('حذف')),
            ]);
    if (depth >= 3 && children.isEmpty)
      return ListTile(
          leading: AccountAvatar(account: a),
          title: Text(a.name),
          trailing: actions);
    return ExpansionTile(
        key: PageStorageKey(a.id),
        leading: AccountAvatar(account: a),
        title: Text(a.name),
        trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [actions, const Icon(Icons.expand_more)]),
        childrenPadding: const EdgeInsetsDirectional.only(start: 16),
        children: [
          for (final child in children) node(child, depth + 1),
          if (depth < 3)
            ListTile(
                leading: Icon(Icons.add_circle_outline,
                    color: Colors.green.shade600),
                title: Text('افزودن حساب',
                    style: TextStyle(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w700)),
                onTap: () => edit(parentId: a.id)),
        ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مدیریت حساب‌ها'), actions: [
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
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: TextButton(onPressed: load, child: Text(error!)))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    const PocketPageBanner(
                      title: 'ساختار حساب‌ها',
                      subtitle:
                          'گروه‌های هزینه و درآمد را به صورت درختی مدیریت کنید.',
                      icon: Icons.account_tree_rounded,
                    ),
                    for (final root in accounts.where(
                        (a) => a.isRoot && a.id != 'bank' && a.id != 'people'))
                      Card(child: node(root, 1)),
                  ]),
      );
}

Future<bool> confirmAccountDelete(
        BuildContext context, String name, bool children) async =>
    await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('حذف حساب؟'),
              content: Text(name +
                  (children
                      ? ' همراه زیرحساب‌ها حذف می‌شود.'
                      : ' حذف می‌شود.')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('انصراف')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('حذف')),
              ],
            )) ??
    false;

class AccountDialog extends StatefulWidget {
  final FinanceAccount? existing;
  final String? parentId;
  final AccountDetailsKind initialKind;
  const AccountDialog(
      {super.key,
      this.existing,
      this.parentId,
      this.initialKind = AccountDetailsKind.general});
  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  late final TextEditingController name,
      balance,
      bankName,
      branch,
      accountNumber,
      iban,
      cardNumber,
      expiry,
      cvv,
      first,
      last,
      phone;
  late bool pay, receive;
  late String icon;
  String? error, bankKey;
  AccountDetailsKind get kind => widget.initialKind;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    TextEditingController field(String? value) =>
        TextEditingController(text: value ?? '');
    name = field(a?.name);
    balance = field((a?.openingBalance ?? 0).toString());
    bankName = field(a?.bankName);
    branch = field(a?.branch);
    bankKey = bankLogoKey(a?.bankName);
    accountNumber = field(a?.accountNumber);
    iban = field(a?.iban);
    cardNumber = field(formatCard(a?.cardNumber ?? ''));
    expiry = field(a?.cardExpiry);
    cvv = field(a?.cvv2);
    first = field(a?.firstName);
    last = field(a?.lastName);
    phone = field(a?.phone);
    pay = a?.canPay ?? true;
    receive = a?.canReceive ?? true;
    icon = a?.icon ?? 'folder';
  }

  @override
  void dispose() {
    for (final c in [
      name,
      balance,
      bankName,
      branch,
      accountNumber,
      iban,
      cardNumber,
      expiry,
      cvv,
      first,
      last,
      phone
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? optional(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> pickIcon() async {
    final value = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
                child: GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    children: [
                  for (final e in accountIcons.entries)
                    IconButton(
                        onPressed: () => Navigator.pop(context, e.key),
                        icon: Icon(e.value))
                ])));
    if (mounted && value != null) setState(() => icon = value);
  }

  void submit() {
    final amount = int.tryParse(normalizeAmount(balance.text));
    final card = cardDigits(cardNumber.text);
    if (amount == null ||
        (kind == AccountDetailsKind.bank &&
            card.isNotEmpty &&
            card.length != 16)) {
      setState(() => error = 'مانده عددی و شماره کارت ۱۶ رقمی وارد کنید.');
      return;
    }
    final selectedBank = optional(bankName);
    final selectedBranch = optional(branch);
    final title = kind == AccountDetailsKind.bank
        ? selectedBank == null
            ? null
            : '$selectedBank${selectedBranch == null ? '' : ' ($selectedBranch)'}'
        : optional(name) ??
            (kind == AccountDetailsKind.person
                ? [first.text.trim(), last.text.trim()].join(' ').trim()
                : null);
    if (title == null || title.isEmpty) {
      setState(() => error = 'عنوان را وارد کنید.');
      return;
    }
    final a = widget.existing;
    Navigator.pop(
        context,
        FinanceAccount(
          id: a?.id ?? newId(),
          parentId: a == null ? widget.parentId : a.parentId,
          name: a?.isRoot == true ? a!.name : title,
          openingBalance: amount,
          icon: icon,
          canPay: pay,
          canReceive: receive,
          detailsKind: kind,
          bankName: kind == AccountDetailsKind.bank ? optional(bankName) : null,
          branch: kind == AccountDetailsKind.bank ? optional(branch) : null,
          accountNumber:
              kind == AccountDetailsKind.bank ? optional(accountNumber) : null,
          iban: kind == AccountDetailsKind.bank ? optional(iban) : null,
          cardNumber:
              kind == AccountDetailsKind.bank && card.isNotEmpty ? card : null,
          cardExpiry: kind == AccountDetailsKind.bank ? optional(expiry) : null,
          cvv2: kind == AccountDetailsKind.bank ? optional(cvv) : null,
          firstName:
              kind != AccountDetailsKind.general ? optional(first) : null,
          lastName: kind != AccountDetailsKind.general ? optional(last) : null,
          phone: kind == AccountDetailsKind.person ? optional(phone) : null,
        ));
  }

  Widget field(TextEditingController c, String label,
          {TextInputType? keyboard, bool obscure = false, bool card = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
              controller: c,
              keyboardType: keyboard,
              obscureText: obscure,
              inputFormatters: card ? [CardNumberFormatter()] : null,
              decoration: InputDecoration(labelText: label)));

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existing == null ? 'حساب جدید' : 'ویرایش حساب'),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (kind != AccountDetailsKind.bank) field(name, 'عنوان'),
          field(balance, 'مانده اولیه به تومان',
              keyboard: const TextInputType.numberWithOptions(signed: true)),
          if (kind == AccountDetailsKind.bank) ...[
            DropdownButton<String>(
                isExpanded: true,
                value: bankKey ?? (bankName.text.isEmpty ? null : 'other'),
                hint: const Text('انتخاب بانک'),
                items: [
                  for (final e in bankCatalog.entries)
                    DropdownMenuItem(
                        value: e.key,
                        child: Row(children: [
                          Image.asset('assets/banks/' + e.key + '.png',
                              width: 28, height: 28),
                          const SizedBox(width: 8),
                          Text(e.value)
                        ])),
                  const DropdownMenuItem(
                      value: 'other', child: Text('بانک دیگر')),
                ],
                onChanged: (v) => setState(() {
                      bankKey = v;
                      if (v != null && v != 'other')
                        bankName.text = bankCatalog[v]!;
                    })),
            if (bankKey == null || bankKey == 'other')
              field(bankName, 'نام بانک'),
            field(branch, 'شعبه'),
            field(accountNumber, 'شماره حساب', keyboard: TextInputType.number),
            field(iban, 'شماره شبا', keyboard: TextInputType.text),
            field(first, 'نام صاحب حساب'),
            field(last, 'نام خانوادگی صاحب حساب'),
            field(cardNumber, 'شماره کارت ۱۶ رقمی',
                keyboard: TextInputType.number, card: true),
            field(expiry, 'تاریخ انقضا'),
            field(cvv, 'CVV2', keyboard: TextInputType.number, obscure: true),
          ] else if (kind == AccountDetailsKind.person) ...[
            field(first, 'نام'),
            field(last, 'نام خانوادگی'),
            field(phone, 'شماره تلفن', keyboard: TextInputType.phone),
          ] else
            TextButton.icon(
                onPressed: pickIcon,
                icon: Icon(accountIcons[icon] ?? Icons.folder_outlined),
                label: const Text('انتخاب آیکون')),
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('امکان پرداخت'),
              value: pay,
              onChanged: (v) => setState(() => pay = v ?? false)),
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('امکان دریافت'),
              value: receive,
              onChanged: (v) => setState(() => receive = v ?? false)),
          if (error != null) Text(error!),
        ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف')),
          FilledButton(onPressed: submit, child: const Text('ذخیره')),
        ],
      );
}
