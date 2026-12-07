import 'package:flutter/foundation.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/models/ui_state.dart';
import '../data/report_sqlite_ds.dart';
import '../repository/report_repository.dart';

/// ViewModel untuk ringkasan dasbor dan laporan keuangan per bulan (`YYYY-MM`).
class ReportViewModel extends ChangeNotifier {
  final ReportRepository _repository;

  ReportViewModel(this._repository);

  UiState<DashboardSummary> _dashboardState = const UiState.initial();
  UiState<MonthlyReport> _monthlyReportState = const UiState.initial();
  String _selectedMonthKey = DateFormatter.toPeriod(DateTime.now());

  UiState<DashboardSummary> get dashboardState => _dashboardState;
  UiState<MonthlyReport> get monthlyReportState => _monthlyReportState;
  String get selectedMonthKey => _selectedMonthKey;

  Future<void> loadDashboardSummary({
    required int accountId,
    String? monthKey,
  }) async {
    final targetMonthKey = monthKey ?? _selectedMonthKey;
    _dashboardState = UiState.loading(previousData: _dashboardState.data);
    notifyListeners();

    try {
      final summary = await _repository.getDashboardSummary(
        accountId: accountId,
        monthKey: targetMonthKey,
      );
      _dashboardState = UiState.success(summary);
    } on AppException catch (e) {
      _dashboardState = UiState.error(
        e.message,
        previousData: _dashboardState.data,
      );
    } catch (e) {
      _dashboardState = UiState.error(
        'Gagal memuat ringkasan dasbor: $e',
        previousData: _dashboardState.data,
      );
    }
    notifyListeners();
  }

  Future<void> loadMonthlyReport({
    required int accountId,
    String? monthKey,
  }) async {
    if (monthKey != null) _selectedMonthKey = monthKey;

    _monthlyReportState = UiState.loading(
      previousData: _monthlyReportState.data,
    );
    notifyListeners();

    try {
      final report = await _repository.getMonthlyReport(
        accountId: accountId,
        monthKey: _selectedMonthKey,
      );
      _monthlyReportState =
          (report.totalIncome == 0 && report.totalExpense == 0)
          ? UiState.empty(data: report)
          : UiState.success(report);
    } on AppException catch (e) {
      _monthlyReportState = UiState.error(
        e.message,
        previousData: _monthlyReportState.data,
      );
    } catch (e) {
      _monthlyReportState = UiState.error(
        'Gagal memuat laporan bulanan: $e',
        previousData: _monthlyReportState.data,
      );
    }
    notifyListeners();
  }
}
