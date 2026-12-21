import '../services/sync_journal.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/family_member.dart';

class FamilyStore {
  static const key = 'family_members_v1';

  Future<List<FamilyMember>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(key);
    if (data == null) return [];
    return (jsonDecode(data) as List)
        .map((item) =>
            FamilyMember.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> save(List<FamilyMember> members) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
        key, jsonEncode(members.map((member) => member.toJson()).toList()));
    if (!saved) throw StateError('Family members could not be saved');
    await SyncJournal()
        .track('members', members.map((a) => a.toJson()).toList());
  }
}
