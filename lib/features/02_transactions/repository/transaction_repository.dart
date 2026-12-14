import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import '../data/category_model.dart';
import '../data/transaction_model.dart';
import '../data/transaction_sqlite_ds.dart';

/// Repository untuk validasi bisnis dan pengelolaan kategori serta transaksi.
class TransactionRepository {
  final TransactionSqliteDataSource _dataSource;

  TransactionRepository(this._dataSource);

  // ==================== Categories ====================

  Future<List<CategoryModel>> getCategories({TransactionType? type}) =>
      _dataSource.getCategories(type: type);

  Future<CategoryModel> createCategory({
    required String name,
    required TransactionType type,
    String iconName = 'category',
    int colorHex = 0xFF607D8B,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori tidak boleh kosong.');
    }
    return _dataSource.insertCategory(
      CategoryModel(
        name: trimmed,
        type: type,
        iconName: iconName,
        colorHex: colorHex,
        isDefault: false,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<CategoryModel> updateCategory(CategoryModel category) async {
    final trimmed = category.name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Nama kategori tidak boleh kosong.');
    }
    return _dataSource.updateCategory(category.copyWith(name: trimmed));
  }

  Future<void> deleteCategory(int categoryId) =>
      _dataSource.deleteCategory(categoryId);

  // ==================== Transactions ====================

  Future<List<TransactionModel>> getTransactions({
    required int accountId,
    String? monthKey,
    TransactionType? type,
    int? categoryId,
    String? searchQuery,
  }) {
    DateTime? startDate;
    DateTime? endDateExclusive;

    if (monthKey != null) {
      startDate = DateFormatter.startOfPeriod(monthKey);
      endDateExclusive = DateFormatter.endOfPeriodExclusive(monthKey);
    }

    return _dataSource.getTransactions(
      accountId: accountId,
      type: type,
      categoryId: categoryId,
      startDate: startDate,
      endDateExclusive: endDateExclusive,
      searchQuery: searchQuery,
    );
  }

  Future<TransactionModel?> getTransactionById(int id) =>
      _dataSource.getTransactionById(id);

  Future<TransactionModel> createTransaction({
    required int accountId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required String title,
    String? note,
    required DateTime transactionDate,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const ValidationException('Judul transaksi tidak boleh kosong.');
    }
    if (amount <= 0) {
      throw const ValidationException('Nominal transaksi harus lebih dari 0.');
    }

    await _validateCategoryMatchesType(categoryId, type);

    final now = DateTime.now();
    final trimmedNote = note?.trim();
    return _dataSource.insertTransaction(
      TransactionModel(
        accountId: accountId,
        categoryId: categoryId,
        type: type,
        amount: amount,
        title: trimmedTitle,
        note: trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote,
        transactionDate: transactionDate,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<TransactionModel> updateTransaction(TransactionModel tx) async {
    final trimmedTitle = tx.title.trim();
    if (trimmedTitle.isEmpty) {
      throw const ValidationException('Judul transaksi tidak boleh kosong.');
    }
    if (tx.amount <= 0) {
      throw const ValidationException('Nominal transaksi harus lebih dari 0.');
    }

    await _validateCategoryMatchesType(tx.categoryId, tx.type);

    final trimmedNote = tx.note?.trim();
    final isNoteEmpty = trimmedNote == null || trimmedNote.isEmpty;
    return _dataSource.updateTransaction(
      tx.copyWith(
        title: trimmedTitle,
        note: isNoteEmpty ? null : trimmedNote,
        clearNote: isNoteEmpty,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteTransaction(int id) => _dataSource.deleteTransaction(id);

  Future<void> _validateCategoryMatchesType(
    int categoryId,
    TransactionType type,
  ) async {
    final category = await _dataSource.getCategoryById(categoryId);
    if (category == null) {
      throw NotFoundException('Kategori dengan ID $categoryId tidak ditemukan.');
    }
    if (category.type != type) {
      throw ValidationException(
        'Kategori "${category.name}" bertipe ${category.type.value}, tidak cocok dengan transaksi ${type.value}.',
      );
    }
  }
}
