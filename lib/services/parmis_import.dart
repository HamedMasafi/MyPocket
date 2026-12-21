import 'package:sqlite3/sqlite3.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../models/entry.dart';
import 'backup_service.dart';
import 'ids.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';

enum ParmisUnit { rial, toman }

class ParmisPlan {
  final List<FinanceAccount> accounts;
  final List<FamilyMember> members;
  final List<Entry> entries;
  final List<String> warnings;
  final int smsCount;
  const ParmisPlan(
      this.accounts, this.members, this.entries, this.warnings, this.smsCount);
}

class ParmisImporter {
  static const rootMap = {
    1: 'expense',
    2: 'income',
    3: 'cash',
    4: 'bank',
    161: 'people'
  };

  ParmisPlan inspect(String path, ParmisUnit unit) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      final tables = db
          .select("SELECT name FROM sqlite_master WHERE type='table'")
          .map((r) => r['name'])
          .toSet();
      if (!{'accounts', 'Activity', 'Bank', 'BankAccounts'}
          .every(tables.contains)) {
        throw const FormatException('پشتیبان پارمیس پشتیبانی نمی‌شود.');
      }
      final warnings = <String>[];
      final raw = {
        for (final r in db.select('SELECT * FROM accounts'))
          r['Ac_id'] as int: r
      };
      final bankRows = db.select('''SELECT b.BAc_ac_id, b.BAc_account_cod,
        b.BAc_cart_number, k.Bank_name FROM BankAccounts b
        LEFT JOIN Bank k ON k.id=b.BAc_bank_id''');
      final banks = {for (final r in bankRows) r['BAc_ac_id'] as int: r};
      final persons = <int, Row>{};
      if (tables.contains('person')) {
        for (final r in db.select(
            'SELECT per_acc_id, per_name, per_family, per_phoneno FROM person')) {
          if (r['per_acc_id'] is int) persons[r['per_acc_id'] as int] = r;
        }
      }
      final accounts = <FinanceAccount>[...accountRoots];
      final mapped = <int, String>{};
      final depth = <int, int>{};
      final labels = <int, String>{};
      final visiting = <int>{};
      String resolve(int id) {
        if (mapped.containsKey(id)) return mapped[id]!;
        if (rootMap.containsKey(id)) {
          depth[id] = 1;
          labels[id] = '';
          return mapped[id] = rootMap[id]!;
        }
        final row = raw[id];
        if (row == null || !visiting.add(id)) return 'wallet';
        final title = (row['Ac_title'] as String?)?.trim();
        final name =
            title == null || title.isEmpty ? 'حساب ' + id.toString() : title;
        final parent = row['Ac_parent_id'] as int? ?? 0;
        String parentId;
        String label = name;
        int level;
        if (parent <= 0) {
          parentId = 'wallet';
          level = 2;
        } else {
          parentId = resolve(parent);
          final parentDepth = depth[parent] ?? 2;
          if (parentDepth >= 3) {
            final ancestor = accounts.where((a) => a.id == parentId);
            parentId = ancestor.isEmpty
                ? 'wallet'
                : ancestor.first.parentId ?? 'wallet';
            label = (labels[parent] ?? '') + ' / ' + name;
            level = 3;
          } else {
            level = parentDepth + 1;
          }
        }
        final appId = 'parmis-account-' + id.toString();
        final bank = banks[id];
        final person = persons[id];
        String? str(Object? v) => v?.toString();
        accounts.add(FinanceAccount(
          id: appId,
          parentId: parentId,
          name: label,
          icon: bank != null
              ? 'bank'
              : person != null
                  ? 'wallet'
                  : 'folder',
          canPay: row['Ac_payable'] == 1,
          canReceive: row['Ac_recivable'] == 1,
          detailsKind: bank != null
              ? AccountDetailsKind.bank
              : person != null
                  ? AccountDetailsKind.person
                  : AccountDetailsKind.general,
          bankName: str(bank?['Bank_name']),
          accountNumber: str(bank?['BAc_account_cod']),
          cardNumber: str(bank?['BAc_cart_number']),
          firstName: str(person?['per_name']),
          lastName: str(person?['per_family']),
          phone: str(person?['per_phoneno']),
        ));
        visiting.remove(id);
        depth[id] = level;
        labels[id] = label;
        return mapped[id] = appId;
      }

      for (final id in raw.keys) {
        resolve(id);
      }
      final members = <FamilyMember>[];
      final memberIds = <int, String>{};
      if (tables.contains('Tag')) {
        for (final r
            in db.select('SELECT TagId, Name FROM Tag WHERE TagTypeId=1')) {
          final id = r['TagId'] as int;
          final memberId = 'parmis-tag-' + id.toString();
          memberIds[id] = memberId;
          members.add(
              FamilyMember(id: memberId, name: r['Name'] as String? ?? 'عضو'));
        }
      }
      final activityMembers = <int, Set<String>>{};
      if (tables.contains('TagActivity')) {
        for (final r
            in db.select('SELECT ActivityId, TagId FROM TagActivity')) {
          final member = memberIds[r['TagId']];
          if (member != null && r['ActivityId'] is int) {
            activityMembers
                .putIfAbsent(r['ActivityId'] as int, () => {})
                .add(member);
          }
        }
      }
      String side(Row row, List<String> columns) {
        for (final column in columns) {
          final id = row[column];
          if (id is int && id > 0 && mapped.containsKey(id)) return mapped[id]!;
        }
        return 'wallet';
      }

      final entries = <Entry>[];
      var invalid = 0, missingTime = 0, fallback = 0;
      final names = {for (final a in accounts) a.id: a.name};
      for (final r in db.select('SELECT * FROM Activity ORDER BY Act_id')) {
        final date = (r['Act_date'] as String? ?? '').trim();
        final parts =
            RegExp(r'^(\d{4})[/-](\d{1,2})[/-](\d{1,2})$').firstMatch(date);
        final amount = r['Act_amount'];
        if (parts == null ||
            amount is! num ||
            !amount.isFinite ||
            amount <= 0 ||
            amount != amount.round()) {
          invalid++;
          continue;
        }
        final time = RegExp(r'^(\d{1,2}):(\d{2})')
            .firstMatch((r['Act_time'] as String? ?? '').trim());
        final hour = time == null ? 0 : int.parse(time.group(1)!);
        final minute = time == null ? 0 : int.parse(time.group(2)!);
        if (time == null) missingTime++;
        DateTime dateTime;
        try {
          if (hour > 23 || minute > 59) {
            invalid++;
            continue;
          }
          dateTime = Jalali(
                  int.parse(parts.group(1)!),
                  int.parse(parts.group(2)!),
                  int.parse(parts.group(3)!),
                  hour,
                  minute)
              .toDateTime();
        } on DateException {
          invalid++;
          continue;
        }
        final kind = r['Act_pay_Root_id'] == 1
            ? EntryKind.expense
            : r['Act_rec_Root_id'] == 2
                ? EntryKind.income
                : EntryKind.transfer;
        final source = side(
            r, ['Act_accRecive_id', 'Act_rec_Subacc_id', 'Act_rec_Root_id']);
        final destination =
            side(r, ['Act_accPay_id', 'Act_pay_Subacc_id', 'Act_pay_Root_id']);
        if (source == 'wallet' || destination == 'wallet') fallback++;
        final categoryId = kind == EntryKind.income ? source : destination;
        final rial = amount.toInt() * (unit == ParmisUnit.toman ? 10 : 1);
        final id = r['Act_id'] as int;
        entries.add(Entry(
          id: newId(),
          kind: kind,
          amount: rial ~/ 10,
          rialRemainder: rial % 10,
          category: names[categoryId] ?? 'واردشده',
          note: r['Act_info'] as String? ?? '',
          date: dateTime,
          sourceAccountId: source,
          destinationAccountId: destination,
          memberIds: activityMembers[id]?.toList() ?? const [],
        ));
      }
      if (invalid > 0)
        warnings.add(invalid.toString() +
            ' تراکنش با تاریخ یا مبلغ نامعتبر وارد نمی‌شود.');
      if (missingTime > 0)
        warnings.add('ساعت ' +
            missingTime.toString() +
            ' تراکنش نامشخص است و ۰۰:۰۰ ثبت می‌شود.');
      if (fallback > 0)
        warnings.add('در ' +
            fallback.toString() +
            ' تراکنش حساب به کیف پول نگاشت شده است.');
      warnings.add(
          'مانده افتتاحیه، بودجه‌ها، اقساط و برچسب‌های پروژه و رویداد جداگانه وارد نمی‌شوند.');
      final smsCount = tables.contains('smsTable')
          ? db.select('SELECT count(*) AS n FROM smsTable').first['n'] as int
          : 0;
      return ParmisPlan(accounts, members, entries, warnings, smsCount);
    } finally {
      db.close();
    }
  }

  Future<void> apply(ParmisPlan plan) async {
    // Import replaces the complete local dataset.
    await BackupService().replace(plan.accounts, plan.members, plan.entries,
        years: [], newDataset: true);
  }
}
