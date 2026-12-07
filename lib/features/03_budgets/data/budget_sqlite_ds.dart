import 'package:sqflite/sqflite.dart';

import '../../../core/constants/db_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import 'budget_model.dart';

/// DataSource SQLite untuk anggaran bulanan (`YYYY-MM`) dan progres pengeluaran.
class BudgetSqliteDataSource {
  final AppDatabase _appDatabase;

  BudgetSqliteDataSource(this._appDatabase);

  Future<Database> get _db => _appDatabase.database;

  Future<BudgetModel> insertBudget(BudgetModel budget) async {
    try {
      final db = await _db;
      final id = await db.insert(DbConstants.tableBudgets, budget.toMap());
      return budget.copyWith(id: id);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw DuplicateDataException(
          'Anggaran untuk kategori ini pada periode ${budget.period} sudah ada.',
          cause: e,
        );
      }
      if (e.toString().contains('FOREIGN KEY constraint failed')) {
        throw const ValidationException(
          'Akun atau kategori anggaran tidak valid.',
        );
      }
      throw AppDatabaseException('Gagal menyimpan anggaran.', cause: e);
    }
  }

  Future<BudgetModel> updateBudget(BudgetModel budget) async {
    if (budget.id == null) {
      throw const ValidationException(
        'ID anggaran wajib diisi untuk pembaruan.',
      );
    }
    try {
      final db = await _db;
      final count = await db.update(
        DbConstants.tableBudgets,
        budget.toMap(),
        where: '${DbConstants.colId} = ?',
        whereArgs: [budget.id],
      );
      if (count == 0) {
        throw NotFoundException(
          'Anggaran dengan ID ${budget.id} tidak ditemukan.',
        );
      }
      return budget;
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw DuplicateDataException(
          'Anggaran untuk kategori ini pada periode ${budget.period} sudah ada.',
          cause: e,
        );
      }
      if (e.toString().contains('FOREIGN KEY constraint failed')) {
        throw const ValidationException(
          'Akun atau kategori anggaran tidak valid.',
        );
      }
      throw AppDatabaseException('Gagal memperbarui anggaran.', cause: e);
    }
  }

  Future<void> deleteBudget(int id) async {
    try {
      final db = await _db;
      final count = await db.delete(
        DbConstants.tableBudgets,
        where: '${DbConstants.colId} = ?',
        whereArgs: [id],
      );
      if (count == 0) {
        throw NotFoundException('Anggaran dengan ID $id tidak ditemukan.');
      }
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal menghapus anggaran.', cause: e);
    }
  }

  Future<BudgetModel?> getBudgetById(int id) async {
    try {
      final db = await _db;
      final rows = await db.query(
        DbConstants.tableBudgets,
        where: '${DbConstants.colId} = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return BudgetModel.fromMap(rows.first);
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil detail anggaran.', cause: e);
    }
  }

  Future<List<BudgetProgressModel>> getBudgetsWithProgress({
    required int accountId,
    required String period,
  }) async {
    try {
      final db = await _db;
      final startMs = DateFormatter.startOfPeriod(
        period,
      ).millisecondsSinceEpoch;
      final endMs = DateFormatter.endOfPeriodExclusive(
        period,
      ).millisecondsSinceEpoch;

      final rows = await db.rawQuery(
        '''
        SELECT
          b.*,
          c.${DbConstants.colCategoryName} AS category_name,
          c.${DbConstants.colCategoryIconName} AS category_icon_name,
          c.${DbConstants.colCategoryColorHex} AS category_color_hex,
          COALESCE(SUM(t.${DbConstants.colTransactionAmount}), 0) AS spent_amount
        FROM ${DbConstants.tableBudgets} b
        INNER JOIN ${DbConstants.tableCategories} c
          ON c.${DbConstants.colId} = b.${DbConstants.colCategoryId}
        LEFT JOIN ${DbConstants.tableTransactions} t
          ON t.${DbConstants.colAccountId} = b.${DbConstants.colAccountId}
          AND t.${DbConstants.colCategoryId} = b.${DbConstants.colCategoryId}
          AND t.${DbConstants.colTransactionType} = 'expense'
          AND t.${DbConstants.colTransactionDate} >= ?
          AND t.${DbConstants.colTransactionDate} < ?
        WHERE b.${DbConstants.colAccountId} = ?
          AND b.${DbConstants.colBudgetPeriod} = ?
        GROUP BY b.${DbConstants.colId}
        ORDER BY c.${DbConstants.colCategoryName} ASC
        ''',
        [startMs, endMs, accountId, period],
      );

      return rows
          .map(
            (row) => BudgetProgressModel(
              budget: BudgetModel.fromMap(row),
              categoryName: row['category_name'] as String,
              categoryIconName:
                  (row['category_icon_name'] as String?) ?? 'category',
              categoryColorHex:
                  (row['category_color_hex'] as int?) ?? 0xFF607D8B,
              spentAmount: (row['spent_amount'] as num?)?.toDouble() ?? 0.0,
            ),
          )
          .toList();
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil progres anggaran.', cause: e);
    }
  }
}
