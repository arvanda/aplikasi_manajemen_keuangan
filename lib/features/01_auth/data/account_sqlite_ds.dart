import 'package:sqflite/sqflite.dart';

import '../../../core/constants/db_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/app_exception.dart';
import 'account_model.dart';

/// SQLite data source for managing local wallet / profile accounts.
class AccountSqliteDataSource {
  final AppDatabase _appDatabase;

  AccountSqliteDataSource(this._appDatabase);

  Future<Database> get _db => _appDatabase.database;

  Future<List<AccountModel>> getAllAccounts() async {
    try {
      final db = await _db;
      final rows = await db.query(
        DbConstants.tableAccounts,
        orderBy:
            '${DbConstants.colAccountIsActive} DESC, ${DbConstants.colId} ASC',
      );
      return rows.map(AccountModel.fromMap).toList();
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil daftar akun.', cause: e);
    }
  }

  Future<AccountModel?> getAccountById(int id) async {
    try {
      final db = await _db;
      final rows = await db.query(
        DbConstants.tableAccounts,
        where: '${DbConstants.colId} = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return AccountModel.fromMap(rows.first);
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil detail akun.', cause: e);
    }
  }

  Future<AccountModel?> getActiveAccount() async {
    try {
      final db = await _db;
      final activeRows = await db.query(
        DbConstants.tableAccounts,
        where: '${DbConstants.colAccountIsActive} = ?',
        whereArgs: [1],
        limit: 1,
      );
      if (activeRows.isNotEmpty) {
        return AccountModel.fromMap(activeRows.first);
      }
      final fallbackRows = await db.query(
        DbConstants.tableAccounts,
        orderBy: '${DbConstants.colId} ASC',
        limit: 1,
      );
      if (fallbackRows.isEmpty) return null;
      return AccountModel.fromMap(fallbackRows.first);
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil akun aktif.', cause: e);
    }
  }

  Future<AccountModel> insertAccount(AccountModel account) async {
    try {
      final db = await _db;
      final insertedId = await db.transaction((txn) async {
        if (account.isActive) {
          await txn.update(DbConstants.tableAccounts, {
            DbConstants.colAccountIsActive: 0,
          });
        }
        return txn.insert(DbConstants.tableAccounts, account.toMap());
      });
      return account.copyWith(id: insertedId);
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal menambahkan akun.', cause: e);
    }
  }

  Future<AccountModel> updateAccount(AccountModel account) async {
    if (account.id == null) {
      throw const ValidationException('ID akun wajib diisi untuk pembaruan.');
    }
    try {
      final db = await _db;
      final updatedCount = await db.transaction((txn) async {
        if (account.isActive) {
          await txn.update(DbConstants.tableAccounts, {
            DbConstants.colAccountIsActive: 0,
          });
        }
        return txn.update(
          DbConstants.tableAccounts,
          account.toMap(),
          where: '${DbConstants.colId} = ?',
          whereArgs: [account.id],
        );
      });
      if (updatedCount == 0) {
        throw NotFoundException('Akun dengan ID ${account.id} tidak ditemukan.');
      }
      return account;
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal memperbarui akun.', cause: e);
    }
  }

  Future<void> setActiveAccount(int accountId) async {
    try {
      final db = await _db;
      await db.transaction((txn) async {
        final existing = await txn.query(
          DbConstants.tableAccounts,
          columns: [DbConstants.colId],
          where: '${DbConstants.colId} = ?',
          whereArgs: [accountId],
          limit: 1,
        );
        if (existing.isEmpty) {
          throw NotFoundException(
            'Akun dengan ID $accountId tidak ditemukan.',
          );
        }
        final now = DateTime.now().millisecondsSinceEpoch;
        await txn.update(DbConstants.tableAccounts, {
          DbConstants.colAccountIsActive: 0,
        });
        await txn.update(
          DbConstants.tableAccounts,
          {
            DbConstants.colAccountIsActive: 1,
            DbConstants.colUpdatedAt: now,
          },
          where: '${DbConstants.colId} = ?',
          whereArgs: [accountId],
        );
      });
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengganti akun aktif.', cause: e);
    }
  }

  Future<void> deleteAccount(int accountId) async {
    try {
      final db = await _db;
      await db.transaction((txn) async {
        final accounts = await txn.query(
          DbConstants.tableAccounts,
          columns: [DbConstants.colId, DbConstants.colAccountIsActive],
          orderBy: '${DbConstants.colId} ASC',
        );
        if (accounts.length <= 1) {
          throw const ValidationException(
            'Tidak dapat menghapus akun terakhir.',
          );
        }
        final target = accounts
            .where((row) => row[DbConstants.colId] == accountId)
            .toList();
        if (target.isEmpty) {
          throw NotFoundException(
            'Akun dengan ID $accountId tidak ditemukan.',
          );
        }
        final wasActive =
            (target.first[DbConstants.colAccountIsActive] as int? ?? 0) == 1;

        await txn.delete(
          DbConstants.tableAccounts,
          where: '${DbConstants.colId} = ?',
          whereArgs: [accountId],
        );

        if (wasActive) {
          final fallback = accounts.firstWhere(
            (row) => row[DbConstants.colId] != accountId,
          );
          await txn.update(
            DbConstants.tableAccounts,
            {
              DbConstants.colAccountIsActive: 1,
              DbConstants.colUpdatedAt: DateTime.now().millisecondsSinceEpoch,
            },
            where: '${DbConstants.colId} = ?',
            whereArgs: [fallback[DbConstants.colId]],
          );
        }
      });
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal menghapus akun.', cause: e);
    }
  }

  Future<double> getCurrentBalance(int accountId) async {
    try {
      final db = await _db;
      final rows = await db.rawQuery(
        '''
        SELECT
          a.${DbConstants.colAccountInitialBalance} +
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionType} = 'income' THEN t.${DbConstants.colTransactionAmount} ELSE 0 END), 0) -
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionType} = 'expense' THEN t.${DbConstants.colTransactionAmount} ELSE 0 END), 0) AS current_balance
        FROM ${DbConstants.tableAccounts} a
        LEFT JOIN ${DbConstants.tableTransactions} t
          ON t.${DbConstants.colAccountId} = a.${DbConstants.colId}
        WHERE a.${DbConstants.colId} = ?
        GROUP BY a.${DbConstants.colId}
        ''',
        [accountId],
      );
      if (rows.isEmpty) {
        throw NotFoundException('Akun dengan ID $accountId tidak ditemukan.');
      }
      return (rows.first['current_balance'] as num?)?.toDouble() ?? 0.0;
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal menghitung saldo akun.', cause: e);
    }
  }
}
