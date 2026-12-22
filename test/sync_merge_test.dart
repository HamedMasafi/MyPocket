import 'package:flutter_test/flutter_test.dart';
import 'package:mypocket/services/sync_journal.dart';

void main() {
  test('independent datasets preserve live records from both directions', () {
    final phone = <String, Json>{
      'entries/phone': {
        'time': 1,
        'device': 'phone',
        'value': {'id': 'phone'}
      },
      'entries/shared': {
        'time': 1,
        'device': 'phone',
        'value': {'id': 'shared'}
      },
    };
    final computer = <String, Json>{
      'entries/shared': {'time': 2, 'device': 'computer', 'value': null},
      'entries/computer': {
        'time': 2,
        'device': 'computer',
        'value': {'id': 'computer'}
      },
    };
    for (final merged in [
      SyncJournal.mergeIndependent(phone, computer),
      SyncJournal.mergeIndependent(computer, phone)
    ]) {
      expect(merged['entries/phone']?['value'], isNotNull);
      expect(merged['entries/computer']?['value'], isNotNull);
      expect(merged['entries/shared']?['value'], isNotNull);
    }
    expect(
        SyncJournal.merge(phone, computer)['entries/shared']?['value'], isNull);
  });
}
