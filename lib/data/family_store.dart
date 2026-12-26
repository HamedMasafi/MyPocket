import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/family_member.dart';
import '../services/sync_journal.dart';

class FamilyStore {
  static const _legacyKey = 'family_members_v1';
  static String? testPath;

  static Database? _db;

  static Future<void> closeForTests() async {
    _db?.close();
    _db = null;
    testPath = null;
  }

  Future<Database> get database async {
    if (_db != null) return _db!;

    final path =
        testPath ?? '${(await getApplicationSupportDirectory()).path}/data.db';

    _db = sqlite3.open(path);

    _db!.execute('''
      CREATE TABLE IF NOT EXISTS family_members (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await _migrateLegacyData(_db!);

    return _db!;
  }

  Future<void> _migrateLegacyData(Database db) async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_legacyKey);

    if (data == null) return;

    final members = (jsonDecode(data) as List)
        .map((item) => FamilyMember.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();

    db.execute('BEGIN TRANSACTION');

    try {
      final result = db.select(
        'SELECT COUNT(*) AS count FROM family_members',
      );

      final count = result.first['count'] as int;

      if (count == 0) {
        final stmt = db.prepare('''
          INSERT INTO family_members (id, name, position)
          VALUES (?, ?, ?)
        ''');

        try {
          for (var i = 0; i < members.length; i++) {
            stmt.execute([
              members[i].id,
              members[i].name,
              i,
            ]);
          }
        } finally {
          stmt.close();
        }
      }

      db.execute('COMMIT');
      await prefs.remove(_legacyKey);
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  Future<List<FamilyMember>> load() async {
    final db = await database;

    final result = db.select('''
      SELECT id, name
      FROM family_members
      ORDER BY position ASC
    ''');

    return result.map((row) {
      return FamilyMember(
        id: row['id'] as String,
        name: row['name'] as String,
      );
    }).toList();
  }

  Future<void> save(List<FamilyMember> members) async {
    final db = await database;

    db.execute('BEGIN TRANSACTION');

    try {
      db.execute('DELETE FROM family_members');

      final stmt = db.prepare('''
        INSERT INTO family_members (id, name, position)
        VALUES (?, ?, ?)
      ''');

      try {
        for (var i = 0; i < members.length; i++) {
          stmt.execute([
            members[i].id,
            members[i].name,
            i,
          ]);
        }
      } finally {
        stmt.close();
      }

      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }

    await SyncJournal().track(
      'members',
      members.map((member) => member.toJson()).toList(),
    );
  }
}
