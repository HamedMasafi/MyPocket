import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../services/card_share_image.dart';
import '../services/pocket_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../services/bank_catalog.dart';
import '../data/account_store.dart';
import '../models/finance_account.dart';
import 'account_avatar.dart';
import 'accounts_screen.dart' show formatCard;

class CardAlbumScreen extends StatefulWidget {
  const CardAlbumScreen({super.key});
  @override
  State<CardAlbumScreen> createState() => _CardAlbumScreenState();
}

class _CardAlbumScreenState extends State<CardAlbumScreen> {
  final pages = PageController(viewportFraction: .88);
  List<FinanceAccount> cards = [];
  int selected = 0;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final all = await AccountStore().load();
      if (mounted)
        setState(() {
          cards = all
              .where((a) =>
                  a.parentId == 'bank' && (a.cardNumber?.isNotEmpty ?? false))
              .toList();
          loading = false;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن کارت‌ها ناموفق بود';
        });
    }
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void goTo(int index) {
    if (index < 0 || index >= cards.length) return;
    pages.animateToPage(index,
        duration: const Duration(milliseconds: 250), curve: Curves.easeInOut);
  }

  Future<void> copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('کپی شد')));
  }

  bool sharing = false;
  Future<void> shareCard(FinanceAccount account) async {
    if (sharing) return;
    var holder = [account.firstName, account.lastName]
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty)
        .join(' ');
    if (holder.isEmpty) {
      final controller = TextEditingController();
      final name = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('نام صاحب کارت'),
                content: TextField(
                    controller: controller,
                    decoration:
                        const InputDecoration(labelText: 'نام و نام خانوادگی')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف')),
                  FilledButton(
                      onPressed: () {
                        if (controller.text.trim().isNotEmpty)
                          Navigator.pop(context, controller.text.trim());
                      },
                      child: const Text('ادامه')),
                ],
              ));
      controller.dispose();
      if (name == null || !mounted) return;
      holder = name;
    }
    setState(() => sharing = true);
    try {
      final number = account.cardNumber!;
      final image = await cardShareImage(
          number: formatCard(number),
          holder: holder,
          bank: account.bankName ?? account.name);
      final text = 'کارت شماره\n$number\nبه نام: $holder';
      if (!mounted) return;
      if (Platform.isLinux) {
        final ok = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
                  title: const Text('ذخیره تصویر کارت'),
                  content: const Text(
                      'در لینوکس تصویر ذخیره و متن کارت کپی می‌شود.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('انصراف')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('ادامه')),
                  ],
                ));
        if (ok != true || !mounted) return;
        final path = await FilePicker.platform.saveFile(
            fileName: 'card.png',
            type: FileType.custom,
            allowedExtensions: ['png']);
        if (path == null) return;
        await File(path).writeAsBytes(image, flush: true);
        await Clipboard.setData(ClipboardData(text: text));
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تصویر ذخیره و متن کپی شد.')));
      } else {
        final box = context.findRenderObject() as RenderBox?;
        await SharePlus.instance.share(ShareParams(
          text: text,
          files: [
            XFile.fromData(Uint8List.fromList(image), mimeType: 'image/png')
          ],
          fileNameOverrides: ['card.png'],
          sharePositionOrigin:
              box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ));
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('اشتراک‌گذاری کارت ناموفق بود.')));
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  Widget detail(String label, String? value, {bool card = false}) => Card(
        child: ListTile(
            title: Text(label),
            subtitle: Text(value == null || value.isEmpty
                ? 'ثبت نشده'
                : card
                    ? formatCard(value)
                    : value),
            trailing: IconButton(
                tooltip: 'کپی',
                icon: const Icon(Icons.copy),
                onPressed:
                    value == null || value.isEmpty ? null : () => copy(value))),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('آلبوم کارت‌ها')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: TextButton(onPressed: load, child: Text(error!)))
                : cards.isEmpty
                    ? const PocketEmptyState(
                        icon: Icons.credit_card_rounded,
                        title: 'آلبوم کارت‌ها خالی است',
                        message: 'کارت را از بخش حساب‌های بانکی اضافه کنید.',
                      )
                    : ListView(children: [
                        SizedBox(
                            height: 190,
                            child: PageView.builder(
                                controller: pages,
                                itemCount: cards.length,
                                onPageChanged: (i) =>
                                    setState(() => selected = i),
                                itemBuilder: (context, i) {
                                  final a = cards[i];
                                  return Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: DecoratedBox(
                                          decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xff5146b9),
                                                    Color(0xff30266d)
                                                  ])),
                                          child: Padding(
                                              padding: const EdgeInsets.all(18),
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Row(children: [
                                                      AccountAvatar(account: a),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                          child: Text(
                                                              a.bankName ??
                                                                  a.name,
                                                              style: const TextStyle(
                                                                  color: Colors
                                                                      .white)))
                                                    ]),
                                                    Directionality(
                                                        textDirection:
                                                            TextDirection.ltr,
                                                        child: Text(
                                                            formatCard(
                                                                a.cardNumber ??
                                                                    ''),
                                                            style: const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontSize: 20,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold))),
                                                    Text(a.name,
                                                        style: const TextStyle(
                                                            color:
                                                                Colors.white)),
                                                  ]))));
                                })),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                  tooltip: 'قبلی',
                                  onPressed: selected > 0
                                      ? () => goTo(selected - 1)
                                      : null,
                                  icon: const Icon(Icons.arrow_back)),
                              Text('${selected + 1} از ${cards.length}'),
                              IconButton(
                                  tooltip: 'بعدی',
                                  onPressed: selected + 1 < cards.length
                                      ? () => goTo(selected + 1)
                                      : null,
                                  icon: const Icon(Icons.arrow_forward)),
                            ]),
                        Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(children: [
                              SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                      onPressed: sharing
                                          ? null
                                          : () => shareCard(cards[selected]),
                                      icon: const Icon(Icons.share),
                                      label: const Text('اشتراک کارت'))),
                              detail('شماره کارت', cards[selected].cardNumber,
                                  card: true),
                              detail('CVV2', cards[selected].cvv2),
                              detail('تاریخ انقضا', cards[selected].cardExpiry),
                            ])),
                      ]),
      );
}
