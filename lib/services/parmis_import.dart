import '../models/bank_observation.dart';
import '../models/fiscal_year.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../models/entry.dart';
import 'backup_service.dart';
import 'ids.dart';
import '../models/finance_account.dart';
import '../models/family_member.dart';
import '../data/sms_store.dart';

enum ParmisUnit { rial, toman }

enum ParmisYearMode { source, calendar }

class ParmisPlan {
  final List<FinanceAccount> accounts;
  final List<FamilyMember> members;
  final List<Entry> entries;
  final List<String> warnings;
  final int smsCount;
  final List<StoredSms> smsMessages;
  final bool hasSmsTable;
  final List<FiscalYear> years;
  final List<BankObservation> observations;
  const ParmisPlan(
      this.accounts, this.members, this.entries, this.warnings, this.smsCount,
      {this.smsMessages = const [],
      this.hasSmsTable = false,
      this.years = const [],
      this.observations = const []});
  ParmisPlan withBalances(
          List<FiscalYear> updated, List<BankObservation> balances) =>
      ParmisPlan(accounts, members, entries, warnings, smsCount,
          smsMessages: smsMessages,
          hasSmsTable: hasSmsTable,
          years: updated,
          observations: balances);
}

class ParmisImporter {
  static const rootMap = {
    1: 'expense',
    2: 'income',
    3: 'cash',
    4: 'bank',
    161: 'people'
  };

  ParmisPlan inspect(String path, ParmisUnit unit,
      {ParmisYearMode yearMode = ParmisYearMode.source}) {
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
        if (row == null || !visiting.add(id)) return 'asset';
        final title = (row['Ac_title'] as String?)?.trim();
        final name =
            title == null || title.isEmpty ? 'حساب ' + id.toString() : title;
        final parent = row['Ac_parent_id'] as int? ?? 0;
        String parentId;
        String label = name;
        int level;
        if (parent <= 0) {
          parentId = 'asset';
          level = 2;
        } else {
          parentId = resolve(parent);
          final parentDepth = depth[parent] ?? 2;
          if (parentDepth >= 3) {
            final ancestor = accounts.where((a) => a.id == parentId);
            parentId = ancestor.isEmpty
                ? 'asset'
                : ancestor.first.parentId ?? 'asset';
            label = (labels[parent] ?? '') + ' / ' + name;
            level = 3;
          } else {
            level = parentDepth + 1;
          }
        }
        final appId = 'parmis-account-' + id.toString();
        final bank = banks[id];
        final person = persons[id];
        if (bank != null) {
          parentId = 'bank';
          label = name;
        } else if (person != null) {
          parentId = 'people';
          label = name;
        }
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
        return 'asset';
      }

      DateTime? fiscalDate(Object? value, {bool end = false}) {
        final m = RegExp(r'^(\d{4})[/-](\d{1,2})[/-](\d{1,2})$')
            .firstMatch(value?.toString() ?? '');
        if (m == null) return null;
        final y = int.parse(m.group(1)!),
            mo = int.parse(m.group(2)!),
            d = int.parse(m.group(3)!);
        try {
          final max = Jalali(y, mo, 1).monthLength;
          if (d < 1 || d > max + (end ? 1 : 0)) return null;
          if (d > max)
            warnings.add('روز پایان سال مالی به آخرین روز معتبر ماه تنظیم شد.');
          return Jalali(y, mo, d > max ? max : d).toDateTime();
        } on DateException {
          return null;
        }
      }

      final years = <FiscalYear>[];
      final fiscalIds = <int, String>{};
      if (yearMode == ParmisYearMode.source && tables.contains('FiscalYear')) {
        final sourceYears =
            db.select('SELECT * FROM FiscalYear ORDER BY fiscal_beginDate');
        for (final row in sourceYears) {
          final start = fiscalDate(row['fiscal_beginDate']);
          final end = fiscalDate(row['fiscal_endDate'], end: true);
          if (start == null || end == null || end.isBefore(start)) {
            warnings.add('یک سال مالی با تاریخ نامعتبر وارد نشد.');
            continue;
          }
          final id = row['fiscal_id'] as int;
          final appId = 'parmis-fiscal-$id';
          fiscalIds[id] = appId;
          years.add(FiscalYear(
              id: appId,
              name: row['fiscal_name']?.toString() ?? 'سال مالی',
              start: start,
              end: end,
              closed: row['fiscal_status'] != 1));
        }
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
        if (source == 'asset' || destination == 'asset') fallback++;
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
          fiscalYearId: fiscalIds[r['Act_Fiscal_id']] ??
              years
                  .where((y) =>
                      !FiscalYear.day(dateTime).isBefore(y.start) &&
                      !FiscalYear.day(dateTime).isAfter(y.end))
                  .firstOrNull
                  ?.id,
        ));
      }
      if (yearMode == ParmisYearMode.calendar || years.isEmpty) {
        final calendarYears = entries
            .map((e) => Jalali.fromDateTime(e.date).year)
            .toSet()
            .toList()
          ..sort();
        for (final y in calendarYears) {
          years.add(FiscalYear(
              id: 'parmis-calendar-$y',
              name: y.toString(),
              start: Jalali(y, 1, 1).toDateTime(),
              end: Jalali(y, 12, Jalali(y, 12, 1).monthLength).toDateTime(),
              closed: y != calendarYears.last));
        }
        for (var i = 0; i < entries.length; i++) {
          final y = Jalali.fromDateTime(entries[i].date).year;
          entries[i] = entries[i].withYear('parmis-calendar-$y');
        }
      }
      if (entries.any((e) => e.fiscalYearId == null)) {
        warnings.add(
            'برخی تراکنش‌ها خارج از بازه سال‌های مالی پارمیس هستند. حالت سال شمسی را انتخاب کنید.');
      }
      warnings.add('مانده ابتدای بانک‌ها باید پس از ایمپورت تأیید شود.');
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
            ' تراکنش حساب به دارایی نگاشت شده است.');
      warnings.add(
          'مانده افتتاحیه، بودجه‌ها، اقساط و برچسب‌های پروژه و رویداد جداگانه وارد نمی‌شوند.');
      final smsMessages = <StoredSms>[];
      var hasSmsTable = false;
      if (tables.contains('smsTable')) {
        final columns = db
            .select('PRAGMA table_info("smsTable")')
            .map((row) => row['name'] as String)
            .toList();
        final normalized = {
          for (final name in columns)
            name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''): name
        };
        String? column(List<String> aliases) {
          for (final alias in aliases) {
            final found = normalized[alias];
            if (found != null) return found;
          }
          return null;
        }

        final contentColumn =
            column(['content', 'body', 'message', 'text', 'smscontent']);
        final senderColumn =
            column(['sender', 'address', 'phone', 'number', 'bankname']);
        final dateColumn = column([
          'date',
          'smsdate',
          'received',
          'receivedat',
          'datetime',
          'timestamp'
        ]);
        final idColumn =
            column(['id', 'smsid', 'messageid', 'uniqueid', 'rowid']);
        final statusColumn = column([
          'registered',
          'isregistered',
          'processed',
          'isprocessed',
          'saved',
          'issaved',
          'recorded',
          'isrecorded',
          'used',
          'isused',
          'status',
          'smsstatus',
          'state',
          'smsstate'
        ]);
        if (contentColumn == null) {
          warnings.add('ساختار پیامک‌های پشتیبان پارمیس پشتیبانی نمی‌شود.');
        } else {
          hasSmsTable = true;
          DateTime? receivedDate(Object? value) {
            if (value is num) {
              final timestamp = value.toInt();
              if (timestamp > 1000000000000 &&
                  timestamp <= 8640000000000000) {
                return DateTime.fromMillisecondsSinceEpoch(timestamp);
              }
              if (timestamp > 1000000000 && timestamp <= 8640000000000) {
                return DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
              }
            }
            final text = value?.toString().trim() ?? '';
            final numeric = int.tryParse(text);
            if (numeric != null) return receivedDate(numeric);
            final jalali = RegExp(
                    r'^(\d{4})[/-](\d{1,2})[/-](\d{1,2})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?$')
                .firstMatch(text);
            if (jalali != null) {
              try {
                return Jalali(
                        int.parse(jalali.group(1)!),
                        int.parse(jalali.group(2)!),
                        int.parse(jalali.group(3)!),
                        int.tryParse(jalali.group(4) ?? '') ?? 0,
                        int.tryParse(jalali.group(5) ?? '') ?? 0,
                        int.tryParse(jalali.group(6) ?? '') ?? 0)
                    .toDateTime();
              } on DateException {
                return null;
              }
            }
            return DateTime.tryParse(text);
          }

          final quotedContent = '"${contentColumn.replaceAll('"', '""')}"';
          final quotedSender = senderColumn == null
              ? null
              : '"${senderColumn.replaceAll('"', '""')}"';
          final quotedDate = dateColumn == null
              ? null
              : '"${dateColumn.replaceAll('"', '""')}"';
          final quotedId = idColumn == null
              ? null
              : '"${idColumn.replaceAll('"', '""')}"';
          final quotedStatus = statusColumn == null
              ? null
              : '"${statusColumn.replaceAll('"', '""')}"';
          final selected = [
            if (quotedId != null) '$quotedId AS imported_id',
            if (quotedStatus != null) '$quotedStatus AS imported_status',
            if (quotedSender != null) '$quotedSender AS imported_sender',
            '$quotedContent AS imported_body',
            if (quotedDate != null) '$quotedDate AS imported_date',
          ].join(', ');
          final smsRows = db.select('SELECT $selected FROM "smsTable"');
          var missingSmsDate = false;
          var unknownSmsStatus = false;
          bool? registeredSms(Object? value) {
            final normalizedStatusColumn =
                statusColumn?.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
            final explicitBoolean = !const {
              'status',
              'smsstatus',
              'state',
              'smsstate'
            }.contains(normalizedStatusColumn);
            if (value is bool) return value;
            if (value is num && explicitBoolean) {
              if (value == 1) return true;
              if (value == 0) return false;
            }
            final rawValue = value?.toString().trim() ?? '';
            final normalizedValue = value
                    ?.toString()
                    .trim()
                    .toLowerCase()
                    .replaceAll(RegExp(r'[^a-z0-9]'), '') ??
                '';
            final persianValue =
                rawValue.replaceAll(RegExp(r'[\s\u0640\u200c\u200f-]'), '');
            if (const {'ثبتشده', 'واردشده', 'ذخیرهشده', 'بله', 'آری'}
                .contains(persianValue)) {
              return true;
            }
            if (const {
              'ثبتنشده',
              'واردنشده',
              'ذخیرهنشده',
              'درانتظار',
              'خیر'
            }.contains(persianValue)) {
              return false;
            }
            if (normalizedValue.isEmpty) return null;
            if (explicitBoolean) {
              if (normalizedValue == '1' ||
                  const {'true', 'yes', 'y'}.contains(normalizedValue)) {
                return true;
              }
              if (normalizedValue == '0' ||
                  const {'false', 'no', 'n'}.contains(normalizedValue)) {
                return false;
              }
            }
            if (const {
              'registered',
              'recorded',
              'processed',
              'converted',
              'saved',
              'used',
              'linked'
            }.contains(normalizedValue)) {
              return true;
            }
            if (const {
              'unregistered',
              'notregistered',
              'unrecorded',
              'notrecorded',
              'unprocessed',
              'notprocessed',
              'pending',
              'new',
              'unsaved',
              'notused',
              'unused',
              'unlinked',
              'notlinked'
            }.contains(normalizedValue)) {
              return false;
            }
            return null;
          }

          for (var index = 0; index < smsRows.length; index++) {
            final row = smsRows[index];
            final received =
                receivedDate(quotedDate == null ? null : row['imported_date']);
            if (received == null) missingSmsDate = true;
            final storedReceived =
                received ?? DateTime.fromMillisecondsSinceEpoch(0);
            final sourceId = quotedId == null
                ? '$index'
                : row['imported_id']?.toString() ?? '$index';
            final status =
                registeredSms(quotedStatus == null ? null : row['imported_status']);
            if (quotedStatus != null && status == null) {
              unknownSmsStatus = true;
            }
            smsMessages.add(StoredSms(
              'parmis-sms:$sourceId:${storedReceived.millisecondsSinceEpoch}',
              quotedSender == null
                  ? ''
                  : row['imported_sender']?.toString() ?? '',
              row['imported_body']?.toString() ?? '',
              storedReceived,
              status: (status ?? true)
                  ? SmsStatus.registered
                  : SmsStatus.pending,
            ));
          }
          if (missingSmsDate) {
            warnings.add(
                'تاریخ دریافت برخی پیامک‌ها خوانده نشد و نامشخص ثبت شد.');
          }
          if (unknownSmsStatus) {
            warnings.add(
                'وضعیت ثبت برخی پیامک‌ها از پشتیبان قابل تشخیص نبود و ثبت‌شده در نظر گرفته شد.');
          }
        }
      }
      return ParmisPlan(accounts, members, entries, warnings, smsMessages.length,
          smsMessages: smsMessages,
          hasSmsTable: hasSmsTable,
          years: years);
    } finally {
      db.close();
    }
  }

  Future<void> apply(ParmisPlan plan, {bool importSms = true}) async {
    // Import replaces the complete local dataset.
    await BackupService().replace(plan.accounts, plan.members, plan.entries,
        years: plan.years, observations: plan.observations, newDataset: true);
    // Only import SMS if user confirms (to prevent duplication when reading from device)
    if (importSms && plan.hasSmsTable) await SmsStore().replaceAll(plan.smsMessages);
  }
}
