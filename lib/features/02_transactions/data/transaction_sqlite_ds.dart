import 'package:sqflite/sqflite.dart';

import '../../../core/constants/db_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/app_exception.dart';
import 'category_model.dart';
import 'transaction_model.dart';

/// DataSource SQLite untuk kategori dan transaksi pemasukan/pengeluaran.
class TransactionSqliteDataSource {
  final AppDatabase _appDatabase;

  TransactionSqliteDataSource(this._appDatabase);

  Future<Database> get _db => _appDatabase.database;

  // ==================== Categories ====================

  Future<List<CategoryModel>> getCategories({TransactionType? type}) async {
    try {
      final db = await _db;
      final rows = await db.query(
        DbConstants.tableCategories,
        where: type != null ? '${DbConstants.colCategoryType} = ?' : null,
        whereArgs: type != null ? [type.value] : null,
        orderBy:
            '${DbConstants.colCategoryIsDefault} DESC, ${DbConstants.colCategoryName} ASC',
      );
      return rows.map(CategoryModel.fromMap).toList();
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil daftar kategori.', cause: e);
    }
  }

  Future<CategoryModel?> getCategoryById(int id) async {
    try {
      final db = await _db;
      final rows = await db.query(
        DbConstants.tableCategories,
        where: '${DbConstants.colId} = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return CategoryModel.fromMap(rows.first);
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil detail kategori.', cause: e);
    }
  }

  Future<CategoryModel> insertCategory(CategoryModel category) async {
    try {
      final db = await _db;
      final id = await db.insert(
        DbConstants.tableCategories,
        category.toMap(),
      );
      return category.copyWith(id: id);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw DuplicateDataException(
          'Kategori "${category.name}" untuk tipe ${category.type.value} sudah ada.',
          cause: e,
        );
      }
      throw AppDatabaseException('Gagal menambahkan kategori.', cause: e);
    }
  }

  Future<CategoryModel> updateCategory(CategoryModel category) async {
    if (category.id == null) {
      throw const ValidationException(
        'ID kategori wajib diisi untuk pembaruan.',
      );
    }
    try {
      final db = await _db;
      final count = await db.update(
        DbConstants.tableCategories,
        category.toMap(),
        where: '${DbConstants.colId} = ?',
        whereArgs: [category.id],
      );
      if (count == 0) {
        throw NotFoundException(
          'Kategori dengan ID ${category.id} tidak ditemukan.',
        );
      }
      return category;
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw DuplicateDataException(
          'Kategori "${category.name}" untuk tipe ${category.type.value} sudah ada.',
          cause: e,
        );
      }
      throw AppDatabaseException('Gagal memperbarui kategori.', cause: e);
    }
  }

  Future<void> deleteCategory(int categoryId) async {
    try {
      final db = await _db;
      final count = await db.delete(
        DbConstants.tableCategories,
        where: '${DbConstants.colId} = ?',
        whereArgs: [categoryId],
      );
      if (count == 0) {
        throw NotFoundException(
          'Kategori dengan ID $categoryId tidak ditemukan.',
        );
      }
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      if (e.toString().contains('FOREIGN KEY constraint failed')) {
        throw const ValidationException(
          'Kategori tidak dapat dihapus karena masih digunakan oleh transaksi.',
        );
      }
      throw AppDatabaseException('Gagal menghapus kategori.', cause: e);
    }
  }

  // ==================== Transactions ====================

  Future<TransactionModel> insertTransaction(TransactionModel tx) async {
    try {
      final db = await _db;
      final id = await db.insert(DbConstants.tableTransactions, tx.toMap());
      return (await getTransactionById(id)) ?? tx.copyWith(id: id);
    } on DatabaseException catch (e) {
      if (e.toString().contains('FOREIGN KEY constraint failed')) {
        throw const ValidationException(
          'Akun atau kategori transaksi tidak valid.',
        );
      }
      throw AppDatabaseException('Gagal menyimpan transaksi.', cause: e);
    }
  }

  Future<TransactionModel> updateTransaction(TransactionModel tx) async {
    if (tx.id == null) {
      throw const ValidationException(
        'ID transaksi wajib diisi untuk pembaruan.',
      );
    }
    try {
      final db = await _db;
      final count = await db.update(
        DbConstants.tableTransactions,
        tx.toMap(),
        where: '${DbConstants.colId} = ?',
        whereArgs: [tx.id],
      );
      if (count == 0) {
        throw NotFoundException(
          'Transaksi dengan ID ${tx.id} tidak ditemukan.',
        );
      }
      return (await getTransactionById(tx.id!)) ?? tx;
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      if (e.toString().contains('FOREIGN KEY constraint failed')) {
        throw const ValidationException(
          'Akun atau kategori transaksi tidak valid.',
        );
      }
      throw AppDatabaseException('Gagal memperbarui transaksi.', cause: e);
    }
  }

  Future<void> deleteTransaction(int id) async {
    try {
      final db = await _db;
      final count = await db.delete(
        DbConstants.tableTransactions,
        where: '${DbConstants.colId} = ?',
        whereArgs: [id],
      );
      if (count == 0) {
        throw NotFoundException('Transaksi dengan ID $id tidak ditemukan.');
      }
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal menghapus transaksi.', cause: e);
    }
  }

  Future<TransactionModel?> getTransactionById(int id) async {
    try {
      final db = await _db;
      final rows = await db.rawQuery(
        '''
        SELECT
          t.*,
          c.${DbConstants.colCategoryName} AS category_name,
          c.${DbConstants.colCategoryIconName} AS category_icon_name,
          c.${DbConstants.colCategoryColorHex} AS category_color_hex
        FROM ${DbConstants.tableTransactions} t
        LEFT JOIN ${DbConstants.tableCategories} c
          ON c.${DbConstants.colId} = t.${DbConstants.colCategoryId}
        WHERE t.${DbConstants.colId} = ?
        LIMIT 1
        ''',
        [id],
      );
      if (rows.isEmpty) return null;
      return TransactionModel.fromMap(rows.first);
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil detail transaksi.', cause: e);
    }
  }

  Future<List<TransactionModel>> getTransactions({
    required int accountId,
    TransactionType? type,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDateExclusive,
    String? searchQuery,
  }) async {
    try {
      final db = await _db;
      final whereClauses = <String>['t.${DbConstants.colAccountId} = ?'];
      final whereArgs = <Object?>[accountId];

      if (type != null) {
        whereClauses.add('t.${DbConstants.colTransactionType} = ?');
        whereArgs.add(type.value);
      }
      if (categoryId != null) {
        whereClauses.add('t.${DbConstants.colCategoryId} = ?');
        whereArgs.add(categoryId);
      }
      if (startDate != null) {
        whereClauses.add('t.${DbConstants.colTransactionDate} >= ?');
        whereArgs.add(startDate.millisecondsSinceEpoch);
      }
      if (endDateExclusive != null) {
        whereClauses.add('t.${DbConstants.colTransactionDate} < ?');
        whereArgs.add(endDateExclusive.millisecondsSinceEpoch);
      }
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final escaped = searchQuery
            .trim()
            .replaceAll(r'\', r'\\')
            .replaceAll('%', r'\%')
            .replaceAll('_', r'\_');
        final pattern = '%$escaped%';
        whereClauses.add(
          "(t.${DbConstants.colTransactionTitle} LIKE ? ESCAPE '\\' "
          "OR COALESCE(t.${DbConstants.colTransactionNote}, '') LIKE ? ESCAPE '\\')",
        );
        whereArgs.addAll([pattern, pattern]);
      }

      final rows = await db.rawQuery(
        '''
        SELECT
          t.*,
          c.${DbConstants.colCategoryName} AS category_name,
          c.${DbConstants.colCategoryIconName} AS category_icon_name,
          c.${DbConstants.colCategoryColorHex} AS category_color_hex
        FROM ${DbConstants.tableTransactions} t
        LEFT JOIN ${DbConstants.tableCategories} c
          ON c.${DbConstants.colId} = t.${DbConstants.colCategoryId}
        WHERE ${whereClauses.join(' AND ')}
        ORDER BY t.${DbConstants.colTransactionDate} DESC, t.${DbConstants.colId} DESC
        ''',
        whereArgs,
      );

      return rows.map(TransactionModel.fromMap).toList();
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil daftar transaksi.', cause: e);
    }
  }
}
