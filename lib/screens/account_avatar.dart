import 'package:material_ui/material_ui.dart';
import '../models/finance_account.dart';
import '../services/bank_catalog.dart';

const accountIcons = <String, IconData>{
  'person': Icons.person_outline,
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
    result =
        result.replaceAll(fa[i], i.toString()).replaceAll(ar[i], i.toString());
  }
  return result;
}

class AccountAvatar extends StatelessWidget {
  final FinanceAccount account;
  const AccountAvatar({super.key, required this.account});
  @override
  Widget build(BuildContext context) {
    final key = bankLogoKey(account.bankName);
    if (account.detailsKind == AccountDetailsKind.bank && key != null) {
      return Image.asset('assets/banks/' + key + '.png', width: 40, height: 40);
    }
    const categories = <String, String>{
      'گوشت': 'fish',
      'ماهی': 'fish',
      'غذا': 'food',
      'خوراک': 'food',
      'اغذیه': 'food',
      'رستوران': 'food',
      'حمل': 'car',
      'تاکسی': 'car',
      'مسکن': 'home',
      'اجاره': 'home',
      'درمان': 'health',
      'پزشک': 'health',
      'آموزش': 'school',
      'مدرسه': 'school',
      'سفر': 'travel',
      'هدیه': 'gift',
      'حقوق': 'work',
      'خرید': 'shopping',
    };
    var icon = account.icon;
    if (icon == 'folder') {
      for (final entry in categories.entries) {
        if (account.name.contains(entry.key)) {
          icon = entry.value;
          break;
        }
      }
    }
    return Icon(account.detailsKind == AccountDetailsKind.person
        ? Icons.person_outline
        : accountIcons[icon] ?? Icons.folder_outlined);
  }
}
