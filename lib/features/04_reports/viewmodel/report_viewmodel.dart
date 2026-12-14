import 'package:flutter/foundation.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/models/ui_state.dart';
import '../../02_transactions/data/transaction_model.dart';
import '../data/report_sqlite_ds.dart';
import '../repository/report_repository.dart';

/// Menyimpan state ringkasan dan laporan berdasarkan satu periode aktif.
///
/// Semua perubahan periode dimuat dari SQLite lokal. Saat periode, akun, dan
/// kata kunci tetap sama, data yang sudah ada dipakai kembali agar ViewModel
/// tidak menjalankan query yang sama berulang kali.
class ReportViewModel extends ChangeNotifier {
  final ReportRepository _repository;

  ReportViewModel(this._repository);

  UiState<DashboardSummary> _dashboardState = const UiState.initial();
  UiState<MonthlyReport> _monthlyReportState = const UiState.initial();
  UiState<List<TransactionModel>> _searchState = const UiState.initial();
  String _selectedPeriod = DateFormatter.toPeriod(DateTime.now());
  String _searchQuery = '';
  int? _activeAccountId;
  int _reportRequest = 0;
  int _searchRequest = 0;
  bool _disposed = false;

  UiState<DashboardSummary> get dashboardState => _dashboardState;
  UiState<MonthlyReport> get monthlyReportState => _monthlyReportState;
  UiState<List<TransactionModel>> get searchState => _searchState;
  String get selectedPeriod => _selectedPeriod;
  String get searchQuery => _searchQuery;

  /// Memuat ringkasan, laporan kategori, dan data pencarian untuk periode aktif.
  Future<void> loadReport({
    required int accountId,
    String? period,
    bool force = false,
  }) async {
    final targetPeriod = _normalizePeriod(period ?? _selectedPeriod);
    final requestIsUnchanged =
        _activeAccountId == accountId && targetPeriod == _selectedPeriod;

    if (!force &&
        requestIsUnchanged &&
        (_monthlyReportState.isSuccess || _monthlyReportState.isEmpty) &&
        (_searchState.isSuccess || _searchState.isEmpty)) {
      return;
    }

    final reportRequest = ++_reportRequest;
    final searchRequest = ++_searchRequest;
    _activeAccountId = accountId;
    _selectedPeriod = targetPeriod;
    _dashboardState = UiState.loading(
      previousData: requestIsUnchanged ? _dashboardState.data : null,
    );
    _monthlyReportState = UiState.loading(
      previousData: requestIsUnchanged ? _monthlyReportState.data : null,
    );
    _searchState = UiState.loading(
      previousData: requestIsUnchanged ? _searchState.data : null,
    );
    notifyListeners();

    try {
      final reportFuture = _repository.getMonthlyReport(
        accountId: accountId,
        monthKey: targetMonthKey,
      );
      final searchFuture = _repository.searchTransactions(
        accountId: accountId,
        period: targetPeriod,
        searchQuery: _searchQuery,
      );
      final results = await Future.wait<Object>([reportFuture, searchFuture]);
      if (_disposed || reportRequest != _reportRequest) return;
      final report = results[0] as MonthlyReport;
      final searchResults = results[1] as List<TransactionModel>;
      final hasTransactions = report.summary.monthlyTransactionCount > 0;

      _dashboardState = hasTransactions
          ? UiState.success(report.summary)
          : UiState.empty(data: report.summary);
      _monthlyReportState = hasTransactions
          ? UiState.success(report)
          : UiState.empty(data: report);
      if (searchRequest == _searchRequest) {
        _searchState = searchResults.isEmpty
            ? UiState.empty(data: searchResults)
            : UiState.success(searchResults);
      }
    } on AppException catch (e) {
      if (_disposed || reportRequest != _reportRequest) return;
      _setErrorStates(e.message);
    } catch (e) {
      if (_disposed || reportRequest != _reportRequest) return;
      _setErrorStates('Gagal memuat laporan bulanan: $e');
    }
    notifyListeners();
  }

  /// API kompatibel untuk pemanggil yang hanya meminta ringkasan dasbor.
  Future<void> loadDashboardSummary({
    required int accountId,
    String? period,
    bool force = false,
  }) => loadReport(accountId: accountId, period: period, force: force);

  /// API kompatibel untuk pemanggil yang hanya meminta laporan bulanan.
  Future<void> loadMonthlyReport({
    required int accountId,
    String? period,
    bool force = false,
  }) => loadReport(accountId: accountId, period: period, force: force);

  /// Berpindah ke periode [monthDelta] bulan dari periode yang sedang aktif.
  Future<void> changePeriod({required int accountId, required int monthDelta}) {
    final parsed = DateFormatter.parsePeriod(_selectedPeriod);
    final next = DateTime(parsed.year, parsed.month + monthDelta);
    return loadReport(
      accountId: accountId,
      period: DateFormatter.toPeriod(next),
    );
  }

  /// Mengganti periode secara eksplisit, misalnya dari month picker.
  Future<void> selectPeriod({required int accountId, required String period}) =>
      loadReport(accountId: accountId, period: period);

  /// Menjalankan pencarian lokal tanpa menjalankan ulang agregasi laporan.
  Future<void> updateSearchQuery({
    required int accountId,
    required String query,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery == _searchQuery &&
        _activeAccountId == accountId &&
        !_searchState.isError) {
      return;
    }

    _searchQuery = cleanQuery;
    if (_activeAccountId != accountId) {
      await loadReport(accountId: accountId, force: true);
      return;
    }

    final request = ++_searchRequest;
    _searchState = const UiState.loading();
    notifyListeners();
    try {
      final results = await _repository.searchTransactions(
        accountId: accountId,
        period: _selectedPeriod,
        searchQuery: cleanQuery,
      );
      if (_disposed || request != _searchRequest) return;
      _searchState = results.isEmpty
          ? UiState.empty(data: results)
          : UiState.success(results);
    } on AppException catch (e) {
      if (_disposed || request != _searchRequest) return;
      _searchState = UiState.error(e.message, previousData: _searchState.data);
    } catch (e) {
      if (_disposed || request != _searchRequest) return;
      _searchState = UiState.error(
        'Gagal mencari transaksi: $e',
        previousData: _searchState.data,
      );
    }
    notifyListeners();
  }

  String _normalizePeriod(String value) {
    DateFormatter.parsePeriod(value);
    return value.trim();
  }

  void _setErrorStates(String message) {
    _dashboardState = UiState.error(
      message,
      previousData: _dashboardState.data,
    );
    _monthlyReportState = UiState.error(
      message,
      previousData: _monthlyReportState.data,
    );
    _searchState = UiState.error(message, previousData: _searchState.data);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
