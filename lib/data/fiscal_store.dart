import 'package:sqlite3/sqlite3.dart';
import 'package:path_provider/path_provider.dart';

import '../models/fiscal_year.dart';
import '../services/sync_journal.dart';

class FiscalStore {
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
    final path =
        testPath ?? '${(await getApplicationSupportDirectory()).path}/data.db';

    final db = sqlite3.open(path);

    db.execute('PRAGMA foreign_keys = ON');

    db.execute('''
      CREATE TABLE IF NOT EXISTS fiscal_years (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        start TEXT NOT NULL,
        end TEXT NOT NULL,
        closed INTEGER NOT NULL DEFAULT 0,
        openings_confirmed INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    db.execute('''
      CREATE TABLE IF NOT EXISTS fiscal_year_bank_openings (
        fiscal_year_id TEXT NOT NULL,
        account_id TEXT NOT NULL,
        amount_rial INTEGER NOT NULL,
        PRIMARY KEY (fiscal_year_id, account_id),
        FOREIGN KEY (fiscal_year_id)
          REFERENCES fiscal_years(id)
          ON DELETE CASCADE
      )
    ''');

    return db;
  }

  Future<List<FiscalYear>> load() async {
    final db = await database;

    final rows = db.select('''
      SELECT *
      FROM fiscal_years
      ORDER BY position ASC
    ''');

    final openingRows = db.select('''
      SELECT fiscal_year_id, account_id, amount_rial
      FROM fiscal_year_bank_openings
    ''');

    final openings = <String, Map<String, int>>{};

    for (final row in openingRows) {
      final yearId = row['fiscal_year_id'] as String;

      openings.putIfAbsent(yearId, () => {});

      openings[yearId]![row['account_id'] as String] =
          row['amount_rial'] as int;
    }

    return rows.map((row) {
      final id = row['id'] as String;

      return FiscalYear(
        id: id,
        name: row['name'] as String,
        start: DateTime.parse(row['start'] as String),
        end: DateTime.parse(row['end'] as String),
        closed: (row['closed'] as int) != 0,
        openingsConfirmed: (row['openings_confirmed'] as int) != 0,
        bankOpeningRial: openings[id] ?? const {},
      );
    }).toList();
  }

  Future<void> save(List<FiscalYear> years) async {
    final db = await database;

    db.execute('BEGIN TRANSACTION');

    try {
      db.execute('DELETE FROM fiscal_year_bank_openings');
      db.execute('DELETE FROM fiscal_years');

      final yearStmt = db.prepare('''
        INSERT INTO fiscal_years (
          id, name, start, end,
          closed, openings_confirmed, position
        ) VALUES (?, ?, ?, ?, ?, ?, ?)
      ''');

      final openingStmt = db.prepare('''
        INSERT INTO fiscal_year_bank_openings (
          fiscal_year_id, account_id, amount_rial
        ) VALUES (?, ?, ?)
      ''');

      try {
        for (var i = 0; i < years.length; i++) {
          final year = years[i];

          yearStmt.execute([
            year.id,
            year.name,
            year.start.toIso8601String(),
            year.end.toIso8601String(),
            year.closed ? 1 : 0,
            year.openingsConfirmed ? 1 : 0,
            i,
          ]);

          for (final entry in year.bankOpeningRial.entries) {
            openingStmt.execute([
              year.id,
              entry.key,
              entry.value,
            ]);
          }
        }
      } finally {
        yearStmt.close();
        openingStmt.close();
      }

      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }

    await SyncJournal().track(
      'years',
      years.map((year) => year.toJson()).toList(),
    );
  }

  Future<FiscalYear?> permittedYear(
    DateTime date, [
    DateTime? now,
  ]) async {
    final years = await load();

    for (final year in years) {
      if (year.permits(date, now ?? DateTime.now())) {
        return year;
      }
    }

    return null;
  }

  Future<bool> permits(
    DateTime date, [
    DateTime? now,
  ]) async {
    final years = await load();
    return years.any((year) => year.permits(date, now ?? DateTime.now()));
  }
}
