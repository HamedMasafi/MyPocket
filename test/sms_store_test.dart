import 'dart:io';
import 'package:sqlite3/sqlite3.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/data/sms_store.dart';
import 'package:mypocket/models/entry.dart';
import 'package:mypocket/services/bank_inbox.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = BankInbox.channel;
  final calls = <MethodCall>[];

  setUp(() {
    SmsStore.testPath = ':memory:';
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await SmsStore.closeForTests();
  });

  test('pending messages are classified from SQLite without reading the phone',
      () async {
    final received = DateTime(2026, 1, 1, 12);
    final id = 'android-sms:1:${received.millisecondsSinceEpoch}';
    await SmsStore().save([
      StoredSms(id, '300087641', 'بلو بانک برداشت پول 2,000 ریال', received),
    ]);

    final messages = await BankInbox().pending([]);

    expect(messages, hasLength(1));
    expect(messages.single.id, id);
    expect(messages.single.rial, 2000);
    expect(calls, isEmpty);
  });

  test('deleted messages stay deleted when the inbox is imported again',
      () async {
    final received = DateTime(2026, 1, 1, 12);
    final sms = StoredSms('android-sms:2:1', 'bank', 'text', received);
    await SmsStore().save([sms]);
    await SmsStore().delete(sms.id);
    await SmsStore().save([sms]);

    expect(await SmsStore().load(), isEmpty);
    expect((await SmsStore().load(status: SmsStatus.deleted)).single.status,
        SmsStatus.deleted);
  });

  test('counts stored messages and those received since a date', () async {
    final today = DateTime(2026, 1, 2, 12);
    await SmsStore().save([
      StoredSms('older', 'bank', 'older', DateTime(2026, 1, 1, 23)),
      StoredSms('today', 'bank', 'today', today),
    ]);

    final counts = await SmsStore().counts(since: DateTime(2026, 1, 2));

    expect(counts.total, 2);
    expect(counts.today, 1);
  });

  test('registered Parmis messages are excluded from pending counts and inbox',
      () async {
    final received = DateTime(2026, 1, 2, 12);
    await SmsStore().save([
      StoredSms('pending', 'bank', 'text', received),
      StoredSms('registered', 'bank', 'text', received,
          status: SmsStatus.registered),
    ]);

    final pending = await SmsStore().load(status: SmsStatus.pending);
    final counts = await SmsStore()
        .counts(since: DateTime(2026, 1, 2), status: SmsStatus.pending);

    expect(pending.map((sms) => sms.id), ['pending']);
    expect(counts.total, 1);
    expect(counts.today, 1);
  });

  test('counts exclude messages linked to a registered transaction', () async {
    await SmsStore().save([
      StoredSms('pending', 'bank', 'text', DateTime(2026, 1, 2)),
      StoredSms('linked', 'bank', 'text', DateTime(2026, 1, 2)),
    ]);

    final counts = await SmsStore().counts(
        since: DateTime(2026, 1, 2),
        status: SmsStatus.pending,
        excludedIds: {'linked'});

    expect(counts.total, 1);
  });

  test('pending counts only count bank SMS not linked to entries', () async {
    final today = DateTime(2026, 1, 2, 12);
    await SmsStore().save([
      StoredSms('bank-today', '300087641', 'بلو برداشت پول 2,000 ریال', today),
      StoredSms('bank-old', '300087641', 'بلو برداشت پول 5,000 ریال',
          DateTime(2026, 1, 1, 9)),
      StoredSms('promo', '1000', 'تخفیف ویژه فروشگاه', today),
      StoredSms('registered', '300087641', 'بلو برداشت پول 9,000 ریال', today,
          status: SmsStatus.registered),
      StoredSms('android-sms:linked:1', '300087641',
          'بلو برداشت پول 3,000 ریال', today),
      StoredSms('future', '300087641', 'بلو برداشت پول 4,000 ریال',
          DateTime(2026, 1, 3, 8)),
    ]);
    final entry = Entry(
        id: 'e1',
        kind: EntryKind.expense,
        amount: 300,
        category: 'خرید',
        note: '',
        date: today,
        smsId: 'android-sms:linked:1');

    final counts = await BankInbox()
        .pendingCounts([entry], now: today.add(const Duration(hours: 1)));

    expect(counts.total, 2);
    expect(counts.today, 1);
  });

  test('migration treats existing Parmis messages as registered', () async {
    final dir = Directory.systemTemp.createTempSync('mypocket-sms-migration-');
    final path = '${dir.path}/data.db';
    final db = sqlite3.open(path);
    db.execute(
        'CREATE TABLE sms_messages (id TEXT PRIMARY KEY, sender TEXT NOT NULL, body TEXT NOT NULL, received_at INTEGER NOT NULL)');
    db.execute(
        "INSERT INTO sms_messages VALUES ('parmis-sms:7:1','bank','text',1)");
    db.close();
    SmsStore.testPath = path;

    try {
      final messages = await SmsStore().load();
      expect(messages.single.status, SmsStatus.registered);
    } finally {
      await SmsStore.closeForTests();
      dir.deleteSync(recursive: true);
    }
  });

  test('migration moves deleted SMS tombstones into the status column',
      () async {
    final dir = Directory.systemTemp.createTempSync('mypocket-sms-deleted-');
    final path = '${dir.path}/data.db';
    final db = sqlite3.open(path);
    db.execute(
        'CREATE TABLE sms_messages (id TEXT PRIMARY KEY, sender TEXT NOT NULL, body TEXT NOT NULL, received_at INTEGER NOT NULL, registered INTEGER NOT NULL DEFAULT 0)');
    db.execute('CREATE TABLE deleted_sms (id TEXT PRIMARY KEY)');
    db.execute("INSERT INTO deleted_sms VALUES ('deleted-id')");
    db.close();
    SmsStore.testPath = path;

    try {
      final deleted = await SmsStore().load(status: SmsStatus.deleted);
      expect(deleted.single.id, 'deleted-id');
      expect(deleted.single.status, SmsStatus.deleted);
      await SmsStore().save([
        StoredSms('deleted-id', 'bank', 'message', DateTime(2026)),
      ]);
      expect(await SmsStore().load(), isEmpty);
    } finally {
      await SmsStore.closeForTests();
      dir.deleteSync(recursive: true);
    }
  });
}
