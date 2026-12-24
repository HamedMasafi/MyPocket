import '../services/pocket_theme.dart';
import 'import_bank_balances_screen.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../services/parmis_import.dart';

class ParmisImportScreen extends StatefulWidget {
  const ParmisImportScreen({super.key});
  @override
  State<ParmisImportScreen> createState() => _ParmisImportScreenState();
}

class _ParmisImportScreenState extends State<ParmisImportScreen> {
  final importer = ParmisImporter();
  ParmisUnit unit = ParmisUnit.rial;
  ParmisYearMode yearMode = ParmisYearMode.source;
  String? path, error;
  ParmisPlan? plan;
  bool busy = false;

  Future<void> choose() async {
    try {
      final file = await openFile();
      if (file == null || !mounted) return;
      path = file.path;
      inspect();
    } catch (_) {
      if (mounted) setState(() => error = 'انتخاب فایل ناموفق بود.');
    }
  }

  void inspect() {
    if (path == null) return;
    setState(() {
      busy = true;
      error = null;
      plan = null;
    });
    try {
      final result = importer.inspect(path!, unit, yearMode: yearMode);
      if (mounted) setState(() => plan = result);
    } catch (_) {
      if (mounted)
        setState(() =>
            error = 'فایل قابل خواندن نیست یا ساختار آن پشتیبانی نمی‌شود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> apply() async {
    if (plan == null) return;
    var ready = plan!;
    if (ready.accounts.any((a) => a.parentId == 'bank')) {
      final reviewed = await Navigator.of(context).push<ParmisPlan>(
          MaterialPageRoute(
              builder: (_) => ImportBankBalancesScreen(plan: ready)));
      if (reviewed == null || !mounted) return;
      ready = reviewed;
    }
    final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('تأیید ورود اطلاعات'),
              content: const Text(
                  'همه اطلاعات فعلی برنامه حذف و با اطلاعات این پشتیبان جایگزین می‌شوند.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('انصراف')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('ورود اطلاعات')),
              ],
            ));
    if (confirm != true || !mounted) return;
    setState(() => busy = true);
    try {
      await importer.apply(ready);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => error = 'ذخیره اطلاعات ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ورود از پارمیس')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const PocketPageBanner(
            title: 'ورود از پارمیس',
            subtitle: 'فایل پشتیبان را برای ورود اطلاعات انتخاب کنید.',
            icon: Icons.file_open_rounded,
          ),
          const Text('فایل پشتیبان SQLite پارمیس را انتخاب کنید.'),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: busy ? null : choose,
              icon: const Icon(Icons.folder_open),
              label: const Text('انتخاب پشتیبان')),
          if (path != null) Text(path!.split('/').last),
          DropdownButton<ParmisUnit>(
              value: unit,
              items: const [
                DropdownMenuItem(
                    value: ParmisUnit.rial,
                    child: Text('واحد مبالغ پشتیبان ریال')),
                DropdownMenuItem(
                    value: ParmisUnit.toman,
                    child: Text('واحد مبالغ پشتیبان تومان')),
              ],
              onChanged: busy
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() => unit = v);
                        inspect();
                      }
                    }),
          DropdownButton<ParmisYearMode>(
              value: yearMode,
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                    value: ParmisYearMode.source,
                    child: Text('سال‌های مالی پارمیس')),
                DropdownMenuItem(
                    value: ParmisYearMode.calendar,
                    child: Text('گروه‌بندی بر اساس سال شمسی کامل')),
              ],
              onChanged: busy
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() => yearMode = v);
                        inspect();
                      }
                    }),
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (plan != null) ...[
            Text('حساب‌ها: ' + plan!.accounts.length.toString()),
            Text('اعضای خانواده: ' + plan!.members.length.toString()),
            Text('سال‌های مالی: ${plan!.years.length}'),
            Text('تراکنش‌ها: ' + plan!.entries.length.toString()),
            Text('پیامک‌های موجود در پشتیبان: ' + plan!.smsCount.toString()),
            for (final warning in plan!.warnings)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(warning)),
            FilledButton(
                onPressed: busy ? null : apply,
                child: const Text('بررسی مانده بانک و ادامه')),
          ],
        ]),
      );
}
