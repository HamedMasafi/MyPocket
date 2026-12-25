import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

class StoredSms {
  final String id, sender, body;
  final DateTime received;
  final bool registered;

  const StoredSms(this.id, this.sender, this.body, this.received,
      {this.registered = false});
}

class SmsStore {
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
    db.execute(
        'CREATE TABLE IF NOT EXISTS sms_messages (id TEXT PRIMARY KEY, sender TEXT NOT NULL, body TEXT NOT NULL, received_at INTEGER NOT NULL)');
    db.execute('CREATE TABLE IF NOT EXISTS deleted_sms (id TEXT PRIMARY KEY)');
    final columns = db
        .select('PRAGMA table_info("sms_messages")')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('registered')) {
      db.execute(
          'ALTER TABLE sms_messages ADD COLUMN registered INTEGER NOT NULL DEFAULT 0');
      db.execute(
          "UPDATE sms_messages SET registered = 1 WHERE id LIKE 'parmis-sms:%'");
    }
    return db;
  }

  Future<void> save(List<StoredSms> messages) async {
    if (messages.isEmpty) return;
    final db = await database;
    final insert = db.prepare(
        'INSERT INTO sms_messages (id, sender, body, received_at, registered) SELECT ?, ?, ?, ?, ? WHERE NOT EXISTS (SELECT 1 FROM deleted_sms WHERE id = ?) ON CONFLICT(id) DO UPDATE SET sender = excluded.sender, body = excluded.body, received_at = excluded.received_at');
    db.execute('BEGIN');
    try {
      for (final message in messages) {
        insert.execute([
          message.id,
          message.sender,
          message.body,
          message.received.millisecondsSinceEpoch,
          message.registered ? 1 : 0,
          message.id,
        ]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    } finally {
      insert.close();
    }
  }

  Future<void> replaceAll(List<StoredSms> messages) async {
    final db = await database;
    final insert = db.prepare(
        'INSERT INTO sms_messages (id, sender, body, received_at, registered) VALUES (?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET sender = excluded.sender, body = excluded.body, received_at = excluded.received_at, registered = excluded.registered');
    db.execute('BEGIN');
    try {
      db.execute('DELETE FROM sms_messages');
      db.execute('DELETE FROM deleted_sms');
      for (final message in messages) {
        insert.execute([
          message.id,
          message.sender,
          message.body,
          message.received.millisecondsSinceEpoch,
          message.registered ? 1 : 0,
        ]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    } finally {
      insert.close();
    }
  }

  Future<void> setRegistered(String id, bool registered) async {
    final db = await database;
    db.execute('UPDATE sms_messages SET registered = ? WHERE id = ?',
        [registered ? 1 : 0, id]);
  }

  Future<void> delete(String id) async {
    final db = await database;
    db.execute('BEGIN');
    try {
      db.execute('INSERT OR IGNORE INTO deleted_sms (id) VALUES (?)', [id]);
      db.execute('DELETE FROM sms_messages WHERE id = ?', [id]);
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  Future<List<StoredSms>> load(
      {DateTime? start, DateTime? end, bool? registered}) async {
    final db = await database;
    final conditions = <String>[];
    final values = <Object>[];
    if (registered != null) {
      conditions.add('registered = ?');
      values.add(registered ? 1 : 0);
    }
    if (start != null) {
      conditions.add('received_at >= ?');
      values.add(start.millisecondsSinceEpoch);
    }
    if (end != null) {
      conditions.add('received_at < ?');
      values.add(end.millisecondsSinceEpoch);
    }
    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    return db
        .select(
            'SELECT id, sender, body, received_at, registered FROM sms_messages $where ORDER BY received_at DESC',
            values)
        .map((row) => StoredSms(
            row['id'] as String,
            row['sender'] as String,
            row['body'] as String,
            DateTime.fromMillisecondsSinceEpoch(row['received_at'] as int),
            registered: row['registered'] == 1))
        .toList();
  }

  Future<({int total, int today})> counts(
      {required DateTime since,
      bool? registered,
      Set<String> excludedIds = const {}}) async {
    final db = await database;
    final conditions = <String>[];
    final values = <Object>[];
    if (registered != null) {
      conditions.add('registered = ?');
      values.add(registered ? 1 : 0);
    }
    if (excludedIds.isNotEmpty) {
      conditions.add(
          'id NOT IN (${List.filled(excludedIds.length, '?').join(', ')})');
      values.addAll(excludedIds);
    }
    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final row = db
        .select(
            'SELECT COUNT(*) AS total, COALESCE(SUM(CASE WHEN received_at >= ? THEN 1 ELSE 0 END), 0) AS today FROM sms_messages $where',
            [since.millisecondsSinceEpoch, ...values])
        .single;
    return (total: row['total'] as int, today: row['today'] as int);
  }
}
