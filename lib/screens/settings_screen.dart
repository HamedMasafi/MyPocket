import 'bank_reconciliation_screen.dart';
import '../services/theme_mode.dart';
import '../services/bank_inbox.dart';
import 'bank_sms_screen.dart';
import 'package:flutter/material.dart';
import 'accounts_screen.dart';
import 'special_accounts_screen.dart';
import 'card_album_screen.dart';
import 'family_screen.dart';
import 'backup_center_screen.dart';
import 'fiscal_year_screen.dart';
import 'sync_screen.dart';
import 'sms_review_screen.dart';
import '../models/finance_account.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final pages = <(String, IconData, Widget)>[
      ('مدیریت حساب‌ها', Icons.account_tree, const AccountsScreen()),
      (
        'حساب‌های بانکی',
        Icons.account_balance,
        const SpecialAccountsScreen(kind: AccountDetailsKind.bank)
      ),
      (
        'حساب اشخاص',
        Icons.people,
        const SpecialAccountsScreen(kind: AccountDetailsKind.person)
      ),
      ('آلبوم کارت‌ها', Icons.credit_card, const CardAlbumScreen()),
      ('اعضای خانواده', Icons.family_restroom, const FamilyScreen()),
      ('تطبیق مانده بانک', Icons.balance, const BankReconciliationScreen()),
      ('سال‌های مالی', Icons.date_range, const FiscalYearScreen()),
      (
        'بررسی پیامک بانکی',
        Icons.sms,
        BankInbox.supported ? const BankSmsScreen() : const SmsReviewScreen()
      ),
      ('مرکز پشتیبان', Icons.save, const BackupCenterScreen()),
      ('همگام‌سازی محلی', Icons.sync, const SyncScreen()),
    ];
    return Scaffold(
        appBar: AppBar(title: const Text('تنظیمات')),
        body: ListView(children: [
          ValueListenableBuilder<ThemeMode>(
              valueListenable: AppTheme.mode,
              builder: (_, mode, __) => SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('تم تیره'),
                  value: mode == ThemeMode.dark,
                  onChanged: AppTheme.setDark)),
          const ListTile(title: Text('تعاریف پایه و ابزارها')),
          for (final page in pages)
            ListTile(
                leading: Icon(page.$2),
                title: Text(page.$1),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => page.$3))),
        ]));
  }
}
