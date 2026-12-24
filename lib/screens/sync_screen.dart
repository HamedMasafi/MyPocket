import '../services/pocket_theme.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../services/sync_service.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});
  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  final service = SyncService();
  StreamSubscription<void>? subscription;
  String? status;
  bool ready = false, busy = false, disposed = false, prompting = false;
  @override
  void initState() {
    super.initState();
    service.approve = incoming;
    start();
  }

  Future<void> start() async {
    try {
      await service.start();
      if (disposed) {
        await service.stop();
        return;
      }
      subscription = service.changes.stream.listen((_) {
        if (mounted) setState(() {});
      });
      if (mounted) setState(() => ready = true);
    } catch (_) {
      if (mounted)
        setState(() => status = 'راه‌اندازی همگام‌سازی محلی ناموفق بود.');
    }
  }

  @override
  void dispose() {
    disposed = true;
    service.approve = null;
    subscription?.cancel();
    service.stop();
    super.dispose();
  }

  Future<bool> incoming(String name, bool join) async {
    if (!mounted || prompting || busy) return false;
    prompting = true;
    try {
      return await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                      title: const Text('درخواست همگام‌سازی'),
                      content: Text(join
                          ? '$name درخواست ادغام اطلاعات دو مجموعه مستقل را دارد.'
                          : '$name درخواست همگام‌سازی تغییرات را دارد.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('رد')),
                        FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('تأیید'))
                      ])) ??
          false;
    } finally {
      prompting = false;
    }
  }

  Future<void> connect(SyncPeer peer) async {
    final join = peer.dataset != service.dataset;
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text('همگام‌سازی با ${peer.name}؟'),
                content: Text(join
                    ? 'اطلاعات هر دو دستگاه ادغام می‌شود. رکوردهای هم‌شناسه با آخرین تغییر انتخاب می‌شوند.'
                    : 'تغییرات هر دو دستگاه همگام می‌شوند.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('تأیید و شروع'))
                ]));
    if (ok != true || !mounted) return;
    setState(() {
      busy = true;
      status = null;
    });
    try {
      await service.sync(peer.address, peer.port, peer.code, join: join);
      if (mounted) setState(() => status = 'همگام‌سازی انجام شد.');
    } catch (e) {
      if (mounted)
        setState(() => status =
            e is StateError ? e.message.toString() : 'اتصال ناموفق بود.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('همگام‌سازی محلی')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const PocketPageBanner(
          title: 'همگام‌سازی دستگاه‌ها',
          subtitle: 'دستگاه‌های آماده در شبکه محلی را انتخاب کنید.',
          icon: Icons.sync_rounded,
        ),
        const Text(
            'صفحه همگام‌سازی را در هر دو دستگاه روی شبکه مشترک باز کنید. انتقال محلی فعلاً رمزگذاری نشده است.'),
        if (ready) ...[
          const ListTile(title: Text('دستگاه‌های پیدا شده')),
          if (service.peers.isEmpty) const Text('در انتظار دستگاه دیگر…'),
          for (final peer in service.peers.values)
            Card(
                child: ListTile(
                    leading: const Icon(Icons.devices),
                    title: Text(peer.name),
                    trailing: const Icon(Icons.sync),
                    onTap: busy || prompting ? null : () => connect(peer))),
        ],
        if (busy) const LinearProgressIndicator(),
        if (status != null) Text(status!),
      ]));
}
