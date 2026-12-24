import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import '../models/entry.dart';
import '../services/sync_journal.dart';

class EntryStore {
  static const _table = 'entries';
  static const _membersTable = 'entry_members';
  static Future<Database>? _database;
  static String? testPath;

  static Future<void> closeForTests() async {
    final db = await _database;
    db?.close();
    _database = null;
    testPath = null;
  }

  Future<Database> get database => _database ??= _open();

  Future<Database> _open() async {
    final path =
        testPath ?? '${(await getApplicationSupportDirectory()).path}/data.db';

    final db = sqlite3.open(path);

    db.execute('''
      CREATE TABLE IF NOT EXISTS $_table (
        id TEXT PRIMARY KEY,
        kind TEXT NOT NULL,
        amount INTEGER NOT NULL,
        rial_remainder INTEGER NOT NULL DEFAULT 0,
        category TEXT NOT NULL,
        note TEXT NOT NULL,
        date TEXT NOT NULL,
        source_account_id TEXT,
        destination_account_id TEXT,
        sms_id TEXT,
        fiscal_year_id TEXT
      )
    ''');

    db.execute('''
      CREATE TABLE IF NOT EXISTS $_membersTable (
        entry_id TEXT NOT NULL,
        member_id TEXT NOT NULL,
        PRIMARY KEY (entry_id, member_id),
        FOREIGN KEY (entry_id) REFERENCES $_table(id)
          ON DELETE CASCADE
      )
    ''');

    return db;
  }

  Future<List<Entry>> load() async {
    final db = await database;

    final rows = db.select('''
      SELECT *
      FROM $_table
      ORDER BY date DESC
    ''');

    final memberRows = db.select('''
      SELECT entry_id, member_id
      FROM $_membersTable
    ''');

    final members = <String, List<String>>{};

    for (final row in memberRows) {
      final entryId = row['entry_id'] as String;
      members.putIfAbsent(entryId, () => []);
      members[entryId]!.add(row['member_id'] as String);
    }

    return rows.map((row) {
      final id = row['id'] as String;

      return Entry(
        id: id,
        kind: EntryKind.values.byName(row['kind'] as String),
        amount: row['amount'] as int,
        rialRemainder: row['rial_remainder'] as int,
        category: row['category'] as String,
        note: row['note'] as String,
        date: DateTime.parse(row['date'] as String),
        sourceAccountId: row['source_account_id'] as String?,
        destinationAccountId: row['destination_account_id'] as String?,
        smsId: row['sms_id'] as String?,
        fiscalYearId: row['fiscal_year_id'] as String?,
        memberIds: members[id] ?? const [],
      );
    }).toList();
  }

  Future<void> save(List<Entry> entries) async {
    final db = await database;

    db.execute('BEGIN TRANSACTION');

    try {
      db.execute('DELETE FROM $_membersTable');
      db.execute('DELETE FROM $_table');

      final entryStmt = db.prepare('''
        INSERT INTO $_table (
          id, kind, amount, rial_remainder,
          category, note, date,
          source_account_id, destination_account_id,
          sms_id, fiscal_year_id
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''');

      final memberStmt = db.prepare('''
        INSERT INTO $_membersTable (entry_id, member_id)
        VALUES (?, ?)
      ''');

      try {
        for (final entry in entries) {
          entryStmt.execute([
            entry.id,
            entry.kind.name,
            entry.amount,
            entry.rialRemainder,
            entry.category,
            entry.note,
            entry.date.toIso8601String(),
            entry.sourceAccountId,
            entry.destinationAccountId,
            entry.smsId,
            entry.fiscalYearId,
          ]);

          for (final memberId in entry.memberIds) {
            memberStmt.execute([entry.id, memberId]);
          }
        }
      } finally {
        entryStmt.dispose();
        memberStmt.dispose();
      }

      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }

    await SyncJournal().track(
      'entries',
      entries.map((entry) => entry.toJson()).toList(),
    );
  }
}
