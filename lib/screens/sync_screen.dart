import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../services/sync_service.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});
  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  final service = SyncService();
  final address = TextEditingController(),
      port = TextEditingController(),
      code = TextEditingController();
  StreamSubscription<void>? subscription;
  List<String> addresses = [];
  String? status;
  bool ready = false, busy = false, disposed = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      await service.start();
      if (disposed) {
        await service.stop();
        return;
      }
      final interfaces =
          await NetworkInterface.list(type: InternetAddressType.IPv4);
      subscription = service.changes.stream.listen((_) {
        if (mounted) setState(() {});
      });
      if (mounted)
        setState(() {
          addresses = interfaces
              .expand((i) => i.addresses)
              .where((a) => !a.isLoopback)
              .map((a) => a.address)
              .toList();
          ready = true;
        });
    } catch (_) {
      if (mounted)
        setState(() => status = 'راه‌اندازی همگام‌سازی محلی ناموفق بود.');
    }
  }

  @override
  void dispose() {
    disposed = true;
    subscription?.cancel();
    service.stop();
    address.dispose();
    port.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> run(bool join) async {
    final p = int.tryParse(port.text);
    if (address.text.trim().isEmpty ||
        p == null ||
        p < 1 ||
        p > 65535 ||
        code.text.length != 6) {
      setState(
          () => status = 'نشانی، پورت و کد شش‌رقمی دستگاه مقابل را وارد کنید.');
      return;
    }
    if (join) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: const Text('پیوستن به دستگاه؟'),
                  content: const Text(
                      'اطلاعات فعلی این دستگاه با اطلاعات دستگاه مقابل جایگزین می‌شود.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('انصراف')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('جایگزینی'))
                  ]));
      if (ok != true || !mounted) return;
    }
    setState(() {
      busy = true;
      status = null;
    });
    try {
      await service.sync(address.text.trim(), p, code.text.trim(), join: join);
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
          const Text(
              'هر دو دستگاه باید این صفحه را در شبکه مشترک باز کنند. انتقال در شبکه محلی رمزگذاری نشده است.'),
          if (ready) ...[
            Card(
                child: ListTile(
                    title: const Text('مشخصات این دستگاه'),
                    subtitle: SelectableText(
                        'نشانی‌ها: ${addresses.join(' ، ')}\nپورت: ${service.server!.port}\nکد: ${service.code}'))),
            const Text('دستگاه‌های پیدا شده'),
            for (final peer in service.peers.values)
              ListTile(
                  title: Text(peer.name),
                  subtitle: Text(peer.endpoint),
                  onTap: () => setState(() {
                        address.text = peer.address;
                        port.text = peer.port.toString();
                      })),
            TextField(
                controller: address,
                decoration:
                    const InputDecoration(labelText: 'نشانی دستگاه مقابل')),
            TextField(
                controller: port,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'پورت')),
            TextField(
                controller: code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration:
                    const InputDecoration(labelText: 'کد دستگاه مقابل')),
            FilledButton(
                onPressed: busy ? null : () => run(false),
                child: const Text('همگام‌سازی تغییرات')),
            OutlinedButton(
                onPressed: busy ? null : () => run(true),
                child: const Text('پیوستن و جایگزینی اطلاعات این دستگاه')),
          ],
          if (busy) const LinearProgressIndicator(),
          if (status != null) Text(status!),
        ]),
      );
}
