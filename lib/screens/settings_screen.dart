import 'about_screen.dart';
import 'home_layout_screen.dart';
import 'package:flutter/material.dart';
import '../services/theme_mode.dart';
import '../services/pocket_theme.dart';
import '../services/bank_inbox.dart';
import '../models/finance_account.dart';
import 'accounts_screen.dart';
import 'special_accounts_screen.dart';
import 'card_album_screen.dart';
import 'family_screen.dart';
import 'backup_center_screen.dart';
import 'fiscal_year_screen.dart';
import 'sync_screen.dart';
import 'sms_review_screen.dart';
import 'bank_reconciliation_screen.dart';
import 'bank_sms_screen.dart';
import 'registered_sms_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget group(BuildContext context, String title, IconData icon,
      List<(String, IconData, Widget)> pages) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: PocketSectionTitle(title: title, icon: icon),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < pages.length; i++) ...[
            ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              leading: PocketIcon(icon: pages[i].$2, size: 40),
              title: Text(pages[i].$1),
              trailing: Icon(Icons.arrow_forward_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => pages[i].$3,
              )),
            ),
            if (i < pages.length - 1)
              const Divider(height: 1, indent: 64, endIndent: 12),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    child: ValueListenableBuilder<ThemeMode>(
                      valueListenable: AppTheme.mode,
                      builder: (_, mode, __) => ListTile(
                        leading:
                            const PocketIcon(icon: Icons.dark_mode_rounded),
                        title: const Text('ظاهر برنامه'),
                        subtitle: DropdownButton<ThemeMode>(
                          value: mode,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(
                                value: ThemeMode.system,
                                child: Text('مطابق سیستم')),
                            DropdownMenuItem(
                                value: ThemeMode.light, child: Text('روشن')),
                            DropdownMenuItem(
                                value: ThemeMode.dark, child: Text('تیره')),
                          ],
                          onChanged: (v) {
                            if (v != null) AppTheme.setMode(v);
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  group(context, 'تعاریف پایه', Icons.category_rounded, [
                    (
                      'مدیریت حساب‌ها',
                      Icons.account_tree_rounded,
                      const AccountsScreen()
                    ),
                    (
                      'حساب‌های بانکی',
                      Icons.account_balance_rounded,
                      const SpecialAccountsScreen(kind: AccountDetailsKind.bank)
                    ),
                    (
                      'حساب اشخاص',
                      Icons.person_rounded,
                      const SpecialAccountsScreen(
                          kind: AccountDetailsKind.person)
                    ),
                    (
                      'اعضای خانواده',
                      Icons.family_restroom_rounded,
                      const FamilyScreen()
                    ),
                    (
                      'سال‌های مالی',
                      Icons.date_range_rounded,
                      const FiscalYearScreen()
                    ),
                  ]),
                  const SizedBox(height: 16),
                  group(context, 'ابزارهای مالی', Icons.wallet_rounded, [
                    (
                      'آلبوم کارت‌ها',
                      Icons.credit_card_rounded,
                      const CardAlbumScreen()
                    ),
                    (
                      'تطبیق مانده بانک',
                      Icons.balance_rounded,
                      const BankReconciliationScreen()
                    ),
                    (
                      'بررسی پیامک بانکی',
                      Icons.sms_rounded,
                      BankInbox.supported
                          ? const BankSmsScreen()
                          : const SmsReviewScreen()
                    ),
                    (
                      'پیامک‌های ثبت‌شده',
                      Icons.mark_email_read_outlined,
                      const RegisteredSmsScreen()
                    ),
                  ]),
                  const SizedBox(height: 16),
                  group(context, 'صفحه اصلی', Icons.dashboard_rounded, [
                    (
                      'ویرایش صفحه اصلی',
                      Icons.dashboard_customize_rounded,
                      const HomeLayoutScreen()
                    ),
                  ]),
                  const SizedBox(height: 16),
                  group(context, 'داده‌ها', Icons.storage_rounded, [
                    (
                      'مرکز پشتیبان',
                      Icons.save_rounded,
                      const BackupCenterScreen()
                    ),
                    ('همگام‌سازی محلی', Icons.sync_rounded, const SyncScreen()),
                  ]),
                  const SizedBox(height: 16),
                  Card(
                      child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('درباره ما'),
                    trailing: const Icon(Icons.arrow_forward_rounded),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const AboutScreen())),
                  )),
                ]),
          )),
        ],
      ),
    );
  }
}
