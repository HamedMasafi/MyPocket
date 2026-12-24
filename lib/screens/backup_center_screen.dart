import '../services/sync_backup.dart';
import '../services/pocket_theme.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../services/backup_service.dart';
import 'parmis_import_screen.dart';

class BackupCenterScreen extends StatefulWidget {
  const BackupCenterScreen({super.key});
  @override
  State<BackupCenterScreen> createState() => _BackupCenterScreenState();
}

class _BackupCenterScreenState extends State<BackupCenterScreen> {
  final service = BackupService();
  bool busy = false;

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> confirm(String text) async =>
      await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: const Text('تأیید'),
                  content: Text(text),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('انصراف')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('تأیید')),
                  ])) ??
      false;

  Future<void> backup() async {
    setState(() => busy = true);
    try {
      final bytes = Uint8List.fromList(utf8.encode(await service.export()));
      final name = 'mypocket-backup-' +
          DateTime.now().millisecondsSinceEpoch.toString() +
          '.json';
      final result = await FilePicker.platform.saveFile(
          fileName: name,
          bytes: bytes,
          type: FileType.custom,
          allowedExtensions: ['json']);
      if (result != null) {
        if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
          await File(result).writeAsBytes(bytes);
        }
        message('پشتیبان ذخیره شد.');
      }
    } catch (_) {
      message('ذخیره پشتیبان ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> restore() async {
    try {
      final file = await openFile();
      if (file == null || !mounted) return;
      final content = await file.readAsString();
      if (!mounted ||
          !await confirm('بازیابی، اطلاعات فعلی برنامه را جایگزین می‌کند.'))
        return;
      if (!mounted) return;
      setState(() => busy = true);
      await service.restore(content);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      message('قالب پشتیبان پشتیبانی نمی‌شود یا بازیابی ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> syncBackups() async {
    try {
      final files = await SyncBackup().list();
      if (!mounted) return;
      if (files.isEmpty) {
        message('پشتیبان پیش از همگام‌سازی موجود نیست.');
        return;
      }
      final file = await showDialog<File>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('پشتیبان‌های پیش از همگام‌سازی'),
                content: SizedBox(
                    width: 420,
                    height: 300,
                    child: ListView(children: [
                      for (final f in files)
                        ListTile(
                            title: Text(f.uri.pathSegments.last),
                            onTap: () => Navigator.pop(context, f)),
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'))
                ],
              ));
      if (file == null ||
          !mounted ||
          !await confirm('این پشتیبان جایگزین اطلاعات فعلی شود؟')) return;
      if (!mounted) return;
      setState(() => busy = true);
      await service.restore(await file.readAsString());
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      message('بازیابی پشتیبان ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (!await confirm(
        'همه اطلاعات فعلی پاک و حساب‌های پیش‌فرض دوباره ایجاد می‌شوند.'))
      return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await service.reset();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      message('بازنشانی ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> importParmis() async {
    final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const ParmisImportScreen()));
    if (ok == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مرکز پشتیبان')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const PocketPageBanner(
            title: 'مدیریت داده‌ها',
            subtitle: 'از اطلاعات پشتیبان بگیرید یا اطلاعات قبلی را وارد کنید.',
            icon: Icons.folder_copy_rounded,
          ),
          for (final item in <(IconData, String, String, VoidCallback)>[
            (
              Icons.save_rounded,
              'پشتیبان‌گیری',
              'ذخیره یک نسخه از اطلاعات',
              backup
            ),
            (
              Icons.restore_rounded,
              'بازگردانی پشتیبان',
              'جایگزینی اطلاعات از فایل پشتیبان',
              restore
            ),
            (
              Icons.history_rounded,
              'پشتیبان‌های همگام‌سازی',
              'بازیابی نسخه پیش از همگام‌سازی',
              syncBackups
            ),
            (
              Icons.file_open_rounded,
              'ایمپورت از پارمیس',
              'ورود اطلاعات از فایل پارمیس',
              importParmis
            ),
            (
              Icons.refresh_rounded,
              'بازنشانی داده‌ها',
              'پاک‌سازی اطلاعات برنامه',
              reset
            ),
          ])
            Card(
              child: ListTile(
                leading: PocketIcon(icon: item.$1),
                title: Text(item.$2),
                subtitle: Text(item.$3),
                trailing: const Icon(Icons.arrow_forward_rounded),
                onTap: busy ? null : item.$4,
              ),
            ),
          if (busy) const LinearProgressIndicator(),
        ]),
      );
}
