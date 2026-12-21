import '../services/pocket_theme.dart';
import '../services/ids.dart';
import 'package:flutter/material.dart';
import '../data/family_store.dart';
import '../models/family_member.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final store = FamilyStore();
  List<FamilyMember> members = [];
  bool loading = true;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await store.load();
      if (mounted)
        setState(() {
          members = result;
          loading = false;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = 'خواندن اعضا ناموفق بود';
        });
    }
  }

  Future<void> save(List<FamilyMember> next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await store.save(next);
      if (mounted) setState(() => members = next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ذخیره اعضا ناموفق بود')),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit([FamilyMember? existing]) async {
    final member = await showDialog<FamilyMember>(
      context: context,
      builder: (_) => MemberDialog(existing: existing),
    );
    if (!mounted || member == null) return;
    await save(existing == null
        ? [...members, member]
        : members.map((m) => m.id == existing.id ? member : m).toList());
  }

  Future<void> remove(FamilyMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف عضو خانواده؟'),
        content: Text(member.name),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await save(members.where((m) => m.id != member.id).toList());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('اعضای خانواده')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: loading || busy || error != null ? null : () => edit(),
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('عضو جدید'),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(error!),
                    TextButton(
                        onPressed: load, child: const Text('تلاش دوباره')),
                  ]))
                : members.isEmpty
                    ? const PocketEmptyState(
                        icon: Icons.family_restroom_rounded,
                        title: 'خانواده شما',
                        message: 'با دکمه عضو جدید، اولین عضو را اضافه کنید.',
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                        children: [
                            const PocketPageBanner(
                              title: 'اعضای خانواده',
                              subtitle:
                                  'اعضا را برای انتخاب در تراکنش‌ها مدیریت کنید.',
                              icon: Icons.family_restroom_rounded,
                            ),
                            for (final member in members)
                              Card(
                                  child: ListTile(
                                leading: const CircleAvatar(
                                    child: Icon(Icons.person_outline)),
                                title: Text(member.name),
                                trailing: PopupMenuButton<String>(
                                  enabled: !busy,
                                  onSelected: (action) {
                                    if (action == 'edit') edit(member);
                                    if (action == 'delete') remove(member);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                        value: 'edit', child: Text('ویرایش')),
                                    PopupMenuItem(
                                        value: 'delete', child: Text('حذف')),
                                  ],
                                ),
                              )),
                          ]),
      );
}

class MemberDialog extends StatefulWidget {
  final FamilyMember? existing;
  const MemberDialog({super.key, this.existing});
  @override
  State<MemberDialog> createState() => _MemberDialogState();
}

class _MemberDialogState extends State<MemberDialog> {
  late final TextEditingController name;
  bool invalid = false;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.existing?.name ?? '');
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void submit() {
    if (name.text.trim().isEmpty) {
      setState(() => invalid = true);
      return;
    }
    Navigator.pop(
        context,
        FamilyMember(
          id: widget.existing?.id ?? newId(),
          name: name.text.trim(),
        ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existing == null ? 'عضو جدید' : 'ویرایش عضو'),
        content: TextField(
            controller: name,
            autofocus: true,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
                labelText: 'نام عضو',
                errorText: invalid ? 'نام را وارد کنید' : null)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف')),
          FilledButton(onPressed: submit, child: const Text('ذخیره')),
        ],
      );
}
