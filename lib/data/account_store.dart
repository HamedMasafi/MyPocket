import 'package:sqlite3/sqlite3.dart';
import 'package:path_provider/path_provider.dart';

import '../models/finance_account.dart';
import '../services/sync_journal.dart';
import 'default_accounts.dart';

class AccountStore {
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
      CREATE TABLE IF NOT EXISTS finance_accounts (
        id TEXT PRIMARY KEY,
        parent_id TEXT,
        name TEXT NOT NULL,
        opening_balance INTEGER NOT NULL DEFAULT 0,
        icon TEXT NOT NULL DEFAULT 'folder',
        can_pay INTEGER NOT NULL DEFAULT 0,
        can_receive INTEGER NOT NULL DEFAULT 0,
        details_kind TEXT NOT NULL DEFAULT 'general',

        bank_name TEXT,
        branch TEXT,
        account_number TEXT,
        iban TEXT,
        card_number TEXT,
        card_expiry TEXT,
        cvv2 TEXT,

        first_name TEXT,
        last_name TEXT,
        phone TEXT,

        position INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY (parent_id)
          REFERENCES finance_accounts(id)
          DEFERRABLE INITIALLY DEFERRED
      )
    ''');

    return db;
  }

  Future<List<FinanceAccount>> load() async {
    final db = await database;

    final rows = db.select('''
      SELECT *
      FROM finance_accounts
      ORDER BY position ASC
    ''');

    if (rows.isEmpty) {
      return loadDefaultAccounts();
    }

    final accounts = rows.map((row) {
      return FinanceAccount.fromJson({
        'id': row['id'],
        'parentId': row['parent_id'],
        'name': row['name'],
        'openingBalance': row['opening_balance'],
        'icon': row['icon'],
        'canPay': (row['can_pay'] as int) != 0,
        'canReceive': (row['can_receive'] as int) != 0,
        'detailsKind': row['details_kind'],
        'bankName': row['bank_name'],
        'branch': row['branch'],
        'accountNumber': row['account_number'],
        'iban': row['iban'],
        'cardNumber': row['card_number'],
        'cardExpiry': row['card_expiry'],
        'cvv2': row['cvv2'],
        'firstName': row['first_name'],
        'lastName': row['last_name'],
        'phone': row['phone'],
      });
    }).toList();

    if (!accounts.any((account) => account.id == 'asset')) {
      accounts.add(
        accountRoots.firstWhere((account) => account.id == 'asset'),
      );
    }

    return accounts;
  }

  Future<void> save(List<FinanceAccount> accounts) async {
    final db = await database;

    db.execute('BEGIN TRANSACTION');

    try {
      db.execute('DELETE FROM finance_accounts');

      final stmt = db.prepare('''
        INSERT INTO finance_accounts (
          id, parent_id, name,
          opening_balance, icon,
          can_pay, can_receive, details_kind,
          bank_name, branch, account_number,
          iban, card_number, card_expiry, cvv2,
          first_name, last_name, phone,
          position
        ) VALUES (
          ?, ?, ?, ?, ?, ?, ?, ?,
          ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
        )
      ''');

      try {
        for (var i = 0; i < accounts.length; i++) {
          final account = accounts[i];

          stmt.execute([
            account.id,
            account.parentId,
            account.name,
            account.openingBalance,
            account.icon,
            account.canPay ? 1 : 0,
            account.canReceive ? 1 : 0,
            account.detailsKind.name,
            account.bankName,
            account.branch,
            account.accountNumber,
            account.iban,
            account.cardNumber,
            account.cardExpiry,
            account.cvv2,
            account.firstName,
            account.lastName,
            account.phone,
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
      'accounts',
      accounts.map((account) => account.toJson()).toList(),
    );
  }
}
