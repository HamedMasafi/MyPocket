import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

enum SmsStatus { pending, registered, deleted }

class StoredSms {
  final String id, sender, body;
  final DateTime received;
  final SmsStatus status;

  const StoredSms(this.id, this.sender, this.body, this.received,
      {this.status = SmsStatus.pending});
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
        "CREATE TABLE IF NOT EXISTS sms_messages (id TEXT PRIMARY KEY, sender TEXT NOT NULL DEFAULT '', body TEXT NOT NULL DEFAULT '', received_at INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'pending')");
    final columns = db
        .select('PRAGMA table_info("sms_messages")')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('status')) {
      db.execute(
          "ALTER TABLE sms_messages ADD COLUMN status TEXT NOT NULL DEFAULT 'pending'");
      if (columns.contains('registered')) {
        db.execute(
            "UPDATE sms_messages SET status = 'registered' WHERE registered = 1");
      } else {
        db.execute(
            "UPDATE sms_messages SET status = 'registered' WHERE id LIKE 'parmis-sms:%'");
      }
    }
    final deletedTable = db.select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'deleted_sms'");
    if (deletedTable.isNotEmpty) {
      db.execute("""
        INSERT OR IGNORE INTO sms_messages (id, sender, body, received_at, status)
        SELECT id, '', '', 0, 'deleted' FROM deleted_sms
      """);
      db.execute('DROP TABLE deleted_sms');
    }
    return db;
  }

  Future<void> save(List<StoredSms> messages) async {
    if (messages.isEmpty) return;
    final db = await database;
    final insert = db.prepare("""
      INSERT INTO sms_messages (id, sender, body, received_at, status)
      SELECT ?, ?, ?, ?, ? WHERE NOT EXISTS (
        SELECT 1 FROM sms_messages WHERE id = ? AND status = 'deleted'
      )
      ON CONFLICT(id) DO UPDATE SET sender = excluded.sender,
        body = excluded.body, received_at = excluded.received_at
    """);
    db.execute('BEGIN');
    try {
      for (final message in messages) {
        insert.execute([
          message.id,
          message.sender,
          message.body,
          message.received.millisecondsSinceEpoch,
          message.status.name,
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
        'INSERT INTO sms_messages (id, sender, body, received_at, status) VALUES (?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET sender = excluded.sender, body = excluded.body, received_at = excluded.received_at, status = excluded.status');
    db.execute('BEGIN');
    try {
      db.execute('DELETE FROM sms_messages');
      for (final message in messages) {
        insert.execute([
          message.id,
          message.sender,
          message.body,
          message.received.millisecondsSinceEpoch,
          message.status.name,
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

  Future<void> setStatus(String id, SmsStatus status) async {
    final db = await database;
    db.execute('UPDATE sms_messages SET status = ? WHERE id = ?',
        [status.name, id]);
  }

  Future<void> delete(String id) async {
    final db = await database;
    db.execute(
        "UPDATE sms_messages SET status = 'deleted' WHERE id = ?", [id]);
  }

  Future<List<StoredSms>> load(
      {DateTime? start, DateTime? end, SmsStatus? status}) async {
    final db = await database;
    final conditions = <String>[];
    final values = <Object>[];
    if (status != null) {
      conditions.add('status = ?');
      values.add(status.name);
    } else {
      conditions.add("status != 'deleted'");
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
            'SELECT id, sender, body, received_at, status FROM sms_messages $where ORDER BY received_at DESC',
            values)
        .map((row) => StoredSms(
            row['id'] as String,
            row['sender'] as String,
            row['body'] as String,
            DateTime.fromMillisecondsSinceEpoch(row['received_at'] as int),
            status: SmsStatus.values.byName(row['status'] as String)))
        .toList();
  }

  Future<({int total, int today})> counts(
      {required DateTime since,
      SmsStatus? status,
      Set<String> excludedIds = const {}}) async {
    final db = await database;
    final conditions = <String>[];
    final values = <Object>[];
    if (status != null) {
      conditions.add('status = ?');
      values.add(status.name);
    } else {
      conditions.add("status != 'deleted'");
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
