import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/data/sms_store.dart';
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
}
