import 'package:flutter/foundation.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/models/ui_state.dart';
import '../data/budget_model.dart';
import '../repository/budget_repository.dart';

/// ViewModel untuk mengelola anggaran bulanan (`YYYY-MM`) dan progres pemakaiannya.
class BudgetViewModel extends ChangeNotifier {
  final BudgetRepository _repository;

  BudgetViewModel(this._repository);

  UiState<List<BudgetProgressModel>> _budgetsState = const UiState.initial();
  String? _actionError;
  int? _activeAccountId;
  String _selectedMonthKey = DateFormatter.toPeriod(DateTime.now());

  UiState<List<BudgetProgressModel>> get budgetsState => _budgetsState;
  List<BudgetProgressModel> get budgets => _budgetsState.data ?? const [];
  String? get actionError => _actionError;
  String get selectedMonthKey => _selectedMonthKey;

  double get totalLimit =>
      budgets.fold(0.0, (sum, item) => sum + item.budget.amountLimit);

  double get totalSpent =>
      budgets.fold(0.0, (sum, item) => sum + item.spentAmount);

  Future<void> loadBudgets({required int accountId, String? monthKey}) async {
    _activeAccountId = accountId;
    if (monthKey != null) _selectedMonthKey = monthKey;

    _budgetsState = UiState.loading(previousData: _budgetsState.data);
    _actionError = null;
    notifyListeners();

    try {
      final items = await _repository.getBudgetsWithProgress(
        accountId: accountId,
        monthKey: _selectedMonthKey,
      );
      _budgetsState = items.isEmpty
          ? const UiState.empty(data: [])
          : UiState.success(items);
    } on AppException catch (e) {
      _budgetsState = UiState.error(
        e.message,
        previousData: _budgetsState.data,
      );
    } catch (e) {
      _budgetsState = UiState.error(
        'Gagal memuat anggaran: $e',
        previousData: _budgetsState.data,
      );
    }
    notifyListeners();
  }

  Future<bool> saveBudget({
    int? id,
    required int accountId,
    required int categoryId,
    required double amountLimit,
    required String monthKey,
    String? note,
  }) async {
    _actionError = null;

    try {
      await _repository.saveBudget(
        id: id,
        accountId: accountId,
        categoryId: categoryId,
        amountLimit: amountLimit,
        monthKey: monthKey,
        note: note,
      );

      await loadBudgets(accountId: accountId, monthKey: monthKey);

      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _actionError = 'Terjadi kesalahan saat menyimpan anggaran: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteBudget(int id) async {
    _actionError = null;
    try {
      await _repository.deleteBudget(id);
      if (_activeAccountId != null) {
        await loadBudgets(
          accountId: _activeAccountId!,
          monthKey: _selectedMonthKey,
        );
      }
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }
}
