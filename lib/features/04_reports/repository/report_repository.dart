import '../../../core/utils/date_formatter.dart';
import '../../02_transactions/data/category_model.dart';
import '../data/report_sqlite_ds.dart';

/// Repository untuk validasi `monthKey` (`YYYY-MM`) dan penyusunan laporan keuangan.
class ReportRepository {
  final ReportSqliteDataSource _dataSource;

  ReportRepository(this._dataSource);

  Future<DashboardSummary> getDashboardSummary({
    required int accountId,
    required String monthKey,
  }) {
    DateFormatter.parsePeriod(monthKey);
    return _dataSource.getDashboardSummary(
      accountId: accountId,
      monthKey: monthKey.trim(),
    );
  }

  Future<MonthlyReport> getMonthlyReport({
    required int accountId,
    required String monthKey,
  }) async {
    DateFormatter.parsePeriod(monthKey);
    final cleanMonthKey = monthKey.trim();

    final results = await Future.wait([
      _dataSource.getDashboardSummary(
        accountId: accountId,
        monthKey: cleanMonthKey,
      ),
      _dataSource.getCategoryBreakdown(
        accountId: accountId,
        monthKey: cleanMonthKey,
        type: TransactionType.expense,
      ),
      _dataSource.getCategoryBreakdown(
        accountId: accountId,
        monthKey: cleanMonthKey,
        type: TransactionType.income,
      ),
    ]);

    final summary = results[0] as DashboardSummary;
    final expenseBreakdown = results[1] as List<CategoryBreakdown>;
    final incomeBreakdown = results[2] as List<CategoryBreakdown>;

    return MonthlyReport(
      accountId: accountId,
      monthKey: cleanMonthKey,
      totalIncome: summary.monthlyIncome,
      totalExpense: summary.monthlyExpense,
      expenseByCategory: expenseBreakdown,
      incomeByCategory: incomeBreakdown,
    );
  }
}
