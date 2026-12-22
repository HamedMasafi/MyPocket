import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'ids.dart';

typedef Json = Map<String, dynamic>;

class SyncJournal {
  static const journalKey = 'sync_journal_v1';
  static const datasetKey = 'dataset_id_v1';
  static const deviceKey = 'device_id_v1';

  Future<String> identifier(String key) async {
    final p = await SharedPreferences.getInstance();
    final old = p.getString(key);
    if (old != null) return old;
    final id = newId();
    await p.setString(key, id);
    return id;
  }

  Future<Map<String, Json>> read() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(journalKey);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)));
  }

  Future<void> write(Map<String, Json> records) async {
    final p = await SharedPreferences.getInstance();
    if (!await p.setString(journalKey, jsonEncode(records)))
      throw StateError('Journal save failed');
  }

  Future<void> newDataset() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(datasetKey, newId());
    await p.remove(journalKey);
  }

  Future<void> track(String collection, List<Json> rows) async {
    final records = await read();
    final device = await identifier(deviceKey);
    final current = {for (final row in rows) row['id'] as String: row};
    final prefix = '$collection/';
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    for (final item in current.entries) {
      final key = prefix + item.key;
      final previous = records[key];
      if (previous == null ||
          jsonEncode(previous['value']) != jsonEncode(item.value)) {
        final time = previous == null
            ? stamp
            : (stamp > (previous['time'] as int)
                ? stamp
                : (previous['time'] as int) + 1);
        records[key] = {'time': time, 'device': device, 'value': item.value};
      }
    }
    for (final key
        in records.keys.where((k) => k.startsWith(prefix)).toList()) {
      if (!current.containsKey(key.substring(prefix.length)) &&
          records[key]!['value'] != null) {
        final previousTime = records[key]!['time'] as int;
        records[key] = {
          'time': stamp > previousTime ? stamp : previousTime + 1,
          'device': device,
          'value': null
        };
      }
    }
    await write(records);
  }

  // Independent datasets have no shared deletion history. Preserve live rows
  // from either side, resolving matching IDs using the usual timestamp rule.
  static Map<String, Json> mergeIndependent(
          Map<String, Json> a, Map<String, Json> b) =>
      merge(
        {
          for (final e in a.entries)
            if (e.value['value'] != null) e.key: e.value
        },
        {
          for (final e in b.entries)
            if (e.value['value'] != null) e.key: e.value
        },
      );

  static Map<String, Json> merge(Map<String, Json> a, Map<String, Json> b) {
    final result = Map<String, Json>.from(a);
    for (final e in b.entries) {
      final old = result[e.key];
      final next = e.value;
      if (old == null ||
          (next['time'] as int) > (old['time'] as int) ||
          ((next['time'] as int) == (old['time'] as int) &&
              (next['device'] as String).compareTo(old['device'] as String) >
                  0)) {
        result[e.key] = next;
      }
    }
    return result;
  }
}
