import 'package:sqflite/sqflite.dart';

import '../../../core/constants/db_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import '../../02_transactions/data/category_model.dart';
import '../../02_transactions/data/transaction_model.dart';

/// Ringkasan saldo dan arus kas bulanan untuk tampilan dasbor.
class DashboardSummary {
  final int accountId;
  final String monthKey;
  final double currentBalance;
  final double monthlyIncome;
  final double monthlyExpense;
  final int monthlyTransactionCount;

  const DashboardSummary({
    required this.accountId,
    required this.monthKey,
    required this.currentBalance,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.monthlyTransactionCount,
  });

  double get monthlyNet => monthlyIncome - monthlyExpense;
}

/// Rincian total dan persentase per kategori pada satu bulan (`YYYY-MM`).
class CategoryBreakdown {
  final int categoryId;
  final String categoryName;
  final String iconName;
  final int colorHex;
  final TransactionType type;
  final double totalAmount;
  final int transactionCount;
  final double percentage;

  const CategoryBreakdown({
    required this.categoryId,
    required this.categoryName,
    required this.iconName,
    required this.colorHex,
    required this.type,
    required this.totalAmount,
    required this.transactionCount,
    required this.percentage,
  });
}

/// Laporan keuangan lengkap untuk satu bulan (`YYYY-MM`).
class MonthlyReport {
  final int accountId;
  final String period;
  final DashboardSummary summary;
  final double totalIncome;
  final double totalExpense;
  final List<CategoryBreakdown> expenseByCategory;
  final List<CategoryBreakdown> incomeByCategory;

  const MonthlyReport({
    required this.accountId,
    required this.period,
    required this.summary,
    required this.totalIncome,
    required this.totalExpense,
    required this.expenseByCategory,
    required this.incomeByCategory,
  });

  double get netCashflow => totalIncome - totalExpense;
}

/// DataSource SQLite untuk agregasi ringkasan dasbor dan laporan bulanan.
class ReportSqliteDataSource {
  final AppDatabase _appDatabase;

  ReportSqliteDataSource(this._appDatabase);

  Future<Database> get _db => _appDatabase.database;

  Future<DashboardSummary> getDashboardSummary({
    required int accountId,
    required String monthKey,
  }) async {
    try {
      final db = await _db;
      final startMs = DateFormatter.startOfPeriod(
        monthKey,
      ).millisecondsSinceEpoch;
      final endMs = DateFormatter.endOfPeriodExclusive(
        monthKey,
      ).millisecondsSinceEpoch;

      final rows = await db.rawQuery(
        '''
        SELECT
          a.${DbConstants.colAccountInitialBalance} +
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionType} = 'income' THEN t.${DbConstants.colTransactionAmount} ELSE 0 END), 0) -
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionType} = 'expense' THEN t.${DbConstants.colTransactionAmount} ELSE 0 END), 0) AS current_balance,
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionType} = 'income' AND t.${DbConstants.colTransactionDate} >= ? AND t.${DbConstants.colTransactionDate} < ? THEN t.${DbConstants.colTransactionAmount} ELSE 0 END), 0) AS monthly_income,
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionType} = 'expense' AND t.${DbConstants.colTransactionDate} >= ? AND t.${DbConstants.colTransactionDate} < ? THEN t.${DbConstants.colTransactionAmount} ELSE 0 END), 0) AS monthly_expense,
          COALESCE(SUM(CASE WHEN t.${DbConstants.colTransactionDate} >= ? AND t.${DbConstants.colTransactionDate} < ? THEN 1 ELSE 0 END), 0) AS monthly_count
        FROM ${DbConstants.tableAccounts} a
        LEFT JOIN ${DbConstants.tableTransactions} t
          ON t.${DbConstants.colAccountId} = a.${DbConstants.colId}
        WHERE a.${DbConstants.colId} = ?
        GROUP BY a.${DbConstants.colId}
        ''',
        [startMs, endMs, startMs, endMs, startMs, endMs, accountId],
      );

      if (rows.isEmpty) {
        throw NotFoundException('Akun dengan ID $accountId tidak ditemukan.');
      }

      final row = rows.first;
      return DashboardSummary(
        accountId: accountId,
        monthKey: monthKey,
        currentBalance: (row['current_balance'] as num?)?.toDouble() ?? 0.0,
        monthlyIncome: (row['monthly_income'] as num?)?.toDouble() ?? 0.0,
        monthlyExpense: (row['monthly_expense'] as num?)?.toDouble() ?? 0.0,
        monthlyTransactionCount: (row['monthly_count'] as int?) ?? 0,
      );
    } on AppException {
      rethrow;
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mengambil ringkasan dasbor.', cause: e);
    }
  }

  Future<List<CategoryBreakdown>> getCategoryBreakdown({
    required int accountId,
    required String monthKey,
    required TransactionType type,
  }) async {
    try {
      final db = await _db;
      final startMs = DateFormatter.startOfPeriod(
        monthKey,
      ).millisecondsSinceEpoch;
      final endMs = DateFormatter.endOfPeriodExclusive(
        monthKey,
      ).millisecondsSinceEpoch;

      final rows = await db.rawQuery(
        '''
        SELECT
          c.${DbConstants.colId} AS category_id,
          c.${DbConstants.colCategoryName} AS category_name,
          c.${DbConstants.colCategoryIconName} AS icon_name,
          c.${DbConstants.colCategoryColorHex} AS color_hex,
          SUM(t.${DbConstants.colTransactionAmount}) AS total_amount,
          COUNT(t.${DbConstants.colId}) AS tx_count
        FROM ${DbConstants.tableTransactions} t
        INNER JOIN ${DbConstants.tableCategories} c
          ON c.${DbConstants.colId} = t.${DbConstants.colCategoryId}
        WHERE t.${DbConstants.colAccountId} = ?
          AND t.${DbConstants.colTransactionType} = ?
          AND t.${DbConstants.colTransactionDate} >= ?
          AND t.${DbConstants.colTransactionDate} < ?
        GROUP BY c.${DbConstants.colId}
        ORDER BY total_amount DESC
        ''',
        [accountId, type.value, startMs, endMs],
      );

      final grandTotal = rows.fold<double>(
        0.0,
        (sum, row) => sum + ((row['total_amount'] as num?)?.toDouble() ?? 0.0),
      );

      return rows.map((row) {
        final amount = (row['total_amount'] as num?)?.toDouble() ?? 0.0;
        final percentage = grandTotal > 0 ? (amount / grandTotal) * 100.0 : 0.0;
        return CategoryBreakdown(
          categoryId: row['category_id'] as int,
          categoryName: row['category_name'] as String,
          iconName: (row['icon_name'] as String?) ?? 'category',
          colorHex: (row['color_hex'] as int?) ?? 0xFF607D8B,
          type: type,
          totalAmount: amount,
          transactionCount: (row['tx_count'] as int?) ?? 0,
          percentage: percentage,
        );
      }).toList();
    } on DatabaseException catch (e) {
      throw AppDatabaseException(
        'Gagal mengambil rincian kategori laporan.',
        cause: e,
      );
    }
  }

  /// Mencari transaksi pada [period] dari sumber SQLite lokal.
  ///
  /// Pencarian meliputi judul, catatan, serta nama kategori agar hasil yang
  /// ditampilkan di halaman laporan tetap sesuai dengan data offline.
  Future<List<TransactionModel>> searchTransactions({
    required int accountId,
    required String period,
    String searchQuery = '',
  }) async {
    try {
      final db = await _db;
      final startMs = DateFormatter.startOfPeriod(
        period,
      ).millisecondsSinceEpoch;
      final endMs = DateFormatter.endOfPeriodExclusive(
        period,
      ).millisecondsSinceEpoch;
      final whereClauses = <String>[
        't.${DbConstants.colAccountId} = ?',
        't.${DbConstants.colTransactionDate} >= ?',
        't.${DbConstants.colTransactionDate} < ?',
      ];
      final whereArgs = <Object?>[accountId, startMs, endMs];
      final query = searchQuery.trim();

      if (query.isNotEmpty) {
        final escaped = query
            .replaceAll(r'\', r'\\')
            .replaceAll('%', r'\%')
            .replaceAll('_', r'\_');
        final pattern = '%$escaped%';
        whereClauses.add(
          "(t.${DbConstants.colTransactionTitle} LIKE ? ESCAPE '\\' "
          "OR COALESCE(t.${DbConstants.colTransactionNote}, '') LIKE ? ESCAPE '\\' "
          "OR c.${DbConstants.colCategoryName} LIKE ? ESCAPE '\\')",
        );
        whereArgs.addAll([pattern, pattern, pattern]);
      }

      final rows = await db.rawQuery('''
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
        ''', whereArgs);

      return rows.map(TransactionModel.fromMap).toList();
    } on DatabaseException catch (e) {
      throw AppDatabaseException('Gagal mencari transaksi laporan.', cause: e);
    }
  }
}
