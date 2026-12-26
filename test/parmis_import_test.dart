import 'package:mypocket/models/finance_account.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/services/parmis_import.dart';
import 'package:mypocket/services/sms_patterns.dart';
import 'package:mypocket/models/entry.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  test('Parmis fixture maps accounts, dates, members and exact rials', () {
    final dir = Directory.systemTemp.createTempSync('mypocket-fixture-');
    final path = dir.path + '/fixture.par';
    final db = sqlite3.open(path);
    db.execute(
        'CREATE TABLE accounts (Ac_id INTEGER, Ac_parent_id INTEGER, Ac_title TEXT, Ac_payable INTEGER, Ac_recivable INTEGER)');
    db.execute('CREATE TABLE Bank (id INTEGER, Bank_name TEXT)');
    db.execute(
        'CREATE TABLE BankAccounts (BAc_ac_id INTEGER, BAc_account_cod TEXT, BAc_cart_number TEXT, BAc_bank_id INTEGER)');
    db.execute(
        'CREATE TABLE Activity (Act_id INTEGER, Act_date TEXT, Act_time TEXT, Act_amount REAL, Act_pay_Root_id INTEGER, Act_rec_Root_id INTEGER, Act_accPay_id INTEGER, Act_accRecive_id INTEGER, Act_pay_Subacc_id INTEGER, Act_rec_Subacc_id INTEGER, Act_info TEXT)');
    db.execute(
        'CREATE TABLE Tag (TagId INTEGER, Name TEXT, TagTypeId INTEGER)');
    db.execute('CREATE TABLE TagActivity (TagId INTEGER, ActivityId INTEGER)');
    db.execute(
        'CREATE TABLE smsTable (SMSID INTEGER, BankName TEXT, Content TEXT, Date TEXT)');
    db.execute("""
      INSERT INTO accounts VALUES
        (1,0,'هزینه',1,0),(2,0,'درآمد',0,1),(3,0,'صندوق',1,1),
        (4,0,'بانک',1,1),(10,1,'غذا',1,0),(11,4,'حساب',1,1),
        (99,0,'حساب مستقل',1,1)
    """);
    db.execute("INSERT INTO Bank VALUES (1,'بانک نمونه')");
    db.execute("INSERT INTO BankAccounts VALUES (11,'001','0000',1)");
    db.execute("""
      INSERT INTO Activity VALUES
        (1,'1405/08/11','07:13',2000001,1,4,10,11,10,11,'نمونه'),
        (2,'1405/08/11','09:00',1000,4,4,11,4,11,4,''),
        (3,'1405/08/11','10:00',500,4,777,10,4040,10,3030,'حساب ناشناخته')
    """);
    db.execute("INSERT INTO Tag VALUES (1,'عضو',1)");
    db.execute('INSERT INTO TagActivity VALUES (1,1)');
    db.execute(
        "INSERT INTO smsTable VALUES (7,'بانک نمونه','واریز ۱۰۰۰ ریال','1405/08/11 07:13')");
    db.close();
    try {
      final plan = ParmisImporter().inspect(path, ParmisUnit.rial);
      expect(plan.entries.length, 3);
      expect(plan.entries.first.kind, EntryKind.expense);
      expect(plan.entries.first.amountInRial, 2000001);
      expect(plan.entries.first.memberIds, ['parmis-tag-1']);
      expect(plan.entries.first.sourceAccountId, 'parmis-account-11');
      expect(plan.entries.last.kind, EntryKind.transfer);
      expect(plan.entries.last.sourceAccountId, 'asset');
      expect(
          plan.accounts.firstWhere((a) => a.id == 'parmis-account-11').bankName,
          'بانک نمونه');
      expect(
          plan.accounts
              .firstWhere((a) => a.id == 'parmis-account-99')
              .parentId,
          'asset');
      expect(plan.smsCount, 1);
      expect(plan.smsMessages.single.id, startsWith('parmis-sms:7:'));
      expect(plan.smsMessages.single.sender, 'بانک نمونه');
      expect(plan.smsMessages.single.body, 'واریز ۱۰۰۰ ریال');
      expect(plan.smsMessages.single.status, SmsStatus.registered);
      expect(plan.smsMessages.single.received,
          Jalali(1405, 8, 11, 7, 13).toDateTime());
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test('Parmis SMS registration status is imported when available', () {
    final dir = Directory.systemTemp.createTempSync('mypocket-sms-status-');
    final path = '${dir.path}/fixture.par';
    final db = sqlite3.open(path);
    db.execute(
        'CREATE TABLE accounts (Ac_id INTEGER, Ac_parent_id INTEGER, Ac_title TEXT, Ac_payable INTEGER, Ac_recivable INTEGER)');
    db.execute('CREATE TABLE Bank (id INTEGER, Bank_name TEXT)');
    db.execute(
        'CREATE TABLE BankAccounts (BAc_ac_id INTEGER, BAc_account_cod TEXT, BAc_cart_number TEXT, BAc_bank_id INTEGER)');
    db.execute(
        'CREATE TABLE Activity (Act_id INTEGER, Act_date TEXT, Act_time TEXT, Act_amount REAL, Act_pay_Root_id INTEGER, Act_rec_Root_id INTEGER, Act_accPay_id INTEGER, Act_accRecive_id INTEGER, Act_pay_Subacc_id INTEGER, Act_rec_Subacc_id INTEGER, Act_info TEXT)');
    db.execute(
        'CREATE TABLE smsTable (SMSID INTEGER, BankName TEXT, Content TEXT, Date TEXT, IsRegistered INTEGER)');
    db.execute(
        "INSERT INTO smsTable VALUES (7,'بانک نمونه','ثبت‌شده','1405/08/11',1),(8,'بانک نمونه','ثبت‌نشده','1405/08/12',0)");
    db.close();
    try {
      final plan = ParmisImporter().inspect(path, ParmisUnit.rial);
      expect(
          plan.smsMessages
              .firstWhere((sms) => sms.body == 'ثبت‌شده')
              .status,
          SmsStatus.registered);
      expect(
          plan.smsMessages
              .firstWhere((sms) => sms.body == 'ثبت‌نشده')
              .status,
          SmsStatus.pending);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  final samplePath = Platform.environment[
      'M Y P O C K E T _ P A R M I S _ S A M P L E'.replaceAll(' ', '')];
  test('local backup aggregate verification', () {
    final plan = ParmisImporter().inspect(samplePath!, ParmisUnit.rial);
    expect(plan.entries, isNotEmpty);
    expect(plan.members, isNotEmpty);
    expect(plan.years, isNotEmpty);
    final bankAccounts =
        plan.accounts.where((a) => a.detailsKind == AccountDetailsKind.bank);
    expect(bankAccounts, isNotEmpty);
    expect(bankAccounts.every((a) => a.parentId == 'bank'), isTrue);
    expect(plan.entries.where((e) => e.fiscalYearId != null), isNotEmpty);
    final calendar = ParmisImporter().inspect(samplePath, ParmisUnit.rial,
        yearMode: ParmisYearMode.calendar);
    expect(calendar.years, isNotEmpty);
    expect(calendar.entries.every((e) => e.fiscalYearId != null), isTrue);
    final banks = Directory('assets/sms_patterns')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .map((f) => jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)
        .toList();
    final patterns = SmsPatterns(banks);
    final db = sqlite3.open(samplePath, mode: OpenMode.readOnly);
    var matched = 0, total = 0;
    try {
      for (final r in db.select('SELECT Content, BankName FROM smsTable')) {
        total++;
        final hint = switch (r['BankName']) {
          'بلوبانک' => 'blu',
          'قرض الحسنه مهرایران' => 'mehr',
          'پاسارگاد' => 'pasargad',
          'خاورمیانه' => 'khavar',
          _ => null,
        };
        if (hint != null &&
            patterns
                .parse(r['Content'] as String? ?? '', bankHint: hint)
                .isNotEmpty) matched++;
      }
    } finally {
      db.close();
    }
    print('Backup entries=' +
        plan.entries.length.toString() +
        ' accounts=' +
        plan.accounts.length.toString() +
        ' members=' +
        plan.members.length.toString() +
        ' SMS matched=' +
        matched.toString() +
        '/' +
        total.toString());
    expect(matched, greaterThan(0));
  },
      skip: samplePath == null
          ? 'Set MYPocket sample environment variable'
          : false);
}
