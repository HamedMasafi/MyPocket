import '../services/sync_journal.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/entry.dart';

class EntryStore {
  static const _key = 'entries_v1';

  Future<List<Entry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_key);
    if (data == null) return [];
    final list = jsonDecode(data) as List<dynamic>;
    return list
        .map((item) => Entry.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<void> save(List<Entry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _key,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
    if (!saved) throw StateError('Could not save entries');
    await SyncJournal()
        .track('entries', entries.map((a) => a.toJson()).toList());
  }
}
