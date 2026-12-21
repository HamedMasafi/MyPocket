import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import '../models/bank_observation.dart';
import '../services/sync_journal.dart';

class BankObservationStore {
  // Tests can use an in-memory database.
  static String? testPath;
  static Future<Database>? _database;
  static Future<void> closeForTests() async {
    final db = await _database;
    db?.close();
    _database = null;
    testPath = null;
  }

  Future<Database> get database => _database ??= _open();
  Future<Database> _open() async {
    final path = testPath ??
        '${(await getApplicationSupportDirectory()).path}/bank_balances.sqlite';
    final db = sqlite3.open(path);
    db.execute(
        'CREATE TABLE IF NOT EXISTS bank_observations (id TEXT PRIMARY KEY, account_id TEXT NOT NULL, observed_at TEXT NOT NULL, balance_rial INTEGER NOT NULL, source TEXT NOT NULL)');
    return db;
  }

  Future<List<BankObservation>> load() async {
    final db = await database;
    return db
        .select('SELECT * FROM bank_observations ORDER BY observed_at DESC')
        .map((r) => BankObservation(
            id: r['id'] as String,
            accountId: r['account_id'] as String,
            at: DateTime.parse(r['observed_at'] as String),
            balanceRial: r['balance_rial'] as int,
            source: r['source'] as String))
        .toList();
  }

  Future<void> save(List<BankObservation> rows) async {
    final db = await database;
    db.execute('BEGIN');
    try {
      db.execute('DELETE FROM bank_observations');
      final insert =
          db.prepare('INSERT INTO bank_observations VALUES (?, ?, ?, ?, ?)');
      try {
        for (final r in rows) {
          insert.execute([
            r.id,
            r.accountId,
            r.at.toIso8601String(),
            r.balanceRial,
            r.source
          ]);
        }
      } finally {
        insert.close();
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
    await SyncJournal()
        .track('observations', rows.map((r) => r.toJson()).toList());
  }

  Future<void> upsert(BankObservation row) async {
    final rows = await load();
    await save([...rows.where((r) => r.id != row.id), row]);
  }
}
