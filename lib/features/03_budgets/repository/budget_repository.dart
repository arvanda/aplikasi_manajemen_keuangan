import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import '../../02_transactions/data/category_model.dart';
import '../../02_transactions/data/transaction_sqlite_ds.dart';
import '../data/budget_model.dart';
import '../data/budget_sqlite_ds.dart';

/// Repository untuk validasi bisnis dan pengelolaan anggaran bulanan (`YYYY-MM`).
class BudgetRepository {
  final BudgetSqliteDataSource _budgetDataSource;
  final TransactionSqliteDataSource _transactionDataSource;

  BudgetRepository(this._budgetDataSource, this._transactionDataSource);

  Future<List<BudgetProgressModel>> getBudgetsWithProgress({
    required int accountId,
    required String monthKey,
  }) {
    DateFormatter.parsePeriod(monthKey);
    return _budgetDataSource.getBudgetsWithProgress(
      accountId: accountId,
      monthKey: monthKey.trim(),
    );
  }

  Future<BudgetModel> saveBudget({
    int? id,
    required int accountId,
    required int categoryId,
    required double amountLimit,
    required String monthKey,
    String? note,
  }) async {
    DateFormatter.parsePeriod(monthKey);
    if (amountLimit <= 0) {
      throw const ValidationException('Batas anggaran harus lebih dari 0.');
    }

    final category = await _transactionDataSource.getCategoryById(categoryId);
    if (category == null) {
      throw NotFoundException('Kategori dengan ID $categoryId tidak ditemukan.');
    }
    if (category.type != TransactionType.expense) {
      throw const ValidationException(
        'Anggaran hanya dapat dibuat untuk kategori pengeluaran.',
      );
    }

    final now = DateTime.now();
    final trimmedMonthKey = monthKey.trim();
    final trimmedNote = note?.trim();
    final cleanNote =
        trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote;

    if (id != null) {
      final existing = await _budgetDataSource.getBudgetById(id);
      if (existing == null) {
        throw NotFoundException('Anggaran dengan ID $id tidak ditemukan.');
      }
      return _budgetDataSource.updateBudget(
        existing.copyWith(
          accountId: accountId,
          categoryId: categoryId,
          amountLimit: amountLimit,
          monthKey: trimmedMonthKey,
          note: cleanNote,
          clearNote: cleanNote == null,
          updatedAt: now,
        ),
      );
    }

    return _budgetDataSource.insertBudget(
      BudgetModel(
        accountId: accountId,
        categoryId: categoryId,
        amountLimit: amountLimit,
        monthKey: trimmedMonthKey,
        note: cleanNote,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> deleteBudget(int id) => _budgetDataSource.deleteBudget(id);
}
