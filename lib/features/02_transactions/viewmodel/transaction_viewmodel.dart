import 'package:flutter/foundation.dart';

import '../../../core/error/app_exception.dart';
import '../../../shared/models/ui_state.dart';
import '../data/category_model.dart';
import '../data/transaction_model.dart';
import '../repository/transaction_repository.dart';

/// ViewModel untuk mengelola daftar transaksi, filter periode `YYYY-MM`, dan kategori.
class TransactionViewModel extends ChangeNotifier {
  final TransactionRepository _repository;

  TransactionViewModel(this._repository);

  UiState<List<TransactionModel>> _transactionsState = const UiState.initial();
  List<CategoryModel> _categories = const [];
  String? _actionError;

  int? _selectedAccountId;
  String? _selectedMonthKey;
  TransactionType? _filterType;
  int? _filterCategoryId;
  String? _searchQuery;

  UiState<List<TransactionModel>> get transactionsState => _transactionsState;
  List<TransactionModel> get transactions =>
      _transactionsState.data ?? const [];
  List<CategoryModel> get categories => _categories;
  String? get actionError => _actionError;
  String? get selectedMonthKey => _selectedMonthKey;

  List<CategoryModel> categoriesByType(TransactionType type) =>
      _categories.where((c) => c.type == type).toList();

  Future<void> loadCategories({TransactionType? type}) async {
    try {
      _categories = await _repository.getCategories(type: type);
      notifyListeners();
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
    }
  }

  Future<void> loadTransactions({
    required int accountId,
    String? monthKey,
    TransactionType? type,
    int? categoryId,
    String? searchQuery,
  }) async {
    _selectedAccountId = accountId;
    _selectedMonthKey = monthKey;
    _filterType = type;
    _filterCategoryId = categoryId;
    _searchQuery = searchQuery;

    _transactionsState = UiState.loading(
      previousData: _transactionsState.data,
    );
    _actionError = null;
    notifyListeners();

    try {
      final items = await _repository.getTransactions(
        accountId: accountId,
        monthKey: monthKey,
        type: type,
        categoryId: categoryId,
        searchQuery: searchQuery,
      );
      _transactionsState = items.isEmpty
          ? const UiState.empty(data: [])
          : UiState.success(items);
    } on AppException catch (e) {
      _transactionsState = UiState.error(
        e.message,
        previousData: _transactionsState.data,
      );
    } catch (e) {
      _transactionsState = UiState.error(
        'Gagal memuat transaksi: $e',
        previousData: _transactionsState.data,
      );
    }
    notifyListeners();
  }

  Future<bool> addTransaction({
    required int accountId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required String title,
    String? note,
    required DateTime transactionDate,
  }) async {
    _actionError = null;
    try {
      await _repository.createTransaction(
        accountId: accountId,
        categoryId: categoryId,
        type: type,
        amount: amount,
        title: title,
        note: note,
        transactionDate: transactionDate,
      );
      await _reloadCurrentFilter(fallbackAccountId: accountId);
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTransaction(TransactionModel transaction) async {
    _actionError = null;
    try {
      await _repository.updateTransaction(transaction);
      await _reloadCurrentFilter(fallbackAccountId: transaction.accountId);
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTransaction(int id) async {
    _actionError = null;
    try {
      await _repository.deleteTransaction(id);
      if (_selectedAccountId != null) {
        await _reloadCurrentFilter(fallbackAccountId: _selectedAccountId!);
      }
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> addCategory({
    required String name,
    required TransactionType type,
    String iconName = 'category',
    int colorHex = 0xFF607D8B,
  }) async {
    _actionError = null;
    try {
      await _repository.createCategory(
        name: name,
        type: type,
        iconName: iconName,
        colorHex: colorHex,
      );
      await loadCategories();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteCategory(int categoryId) async {
    _actionError = null;
    try {
      await _repository.deleteCategory(categoryId);
      await loadCategories();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> _reloadCurrentFilter({required int fallbackAccountId}) async {
    await loadTransactions(
      accountId: _selectedAccountId ?? fallbackAccountId,
      monthKey: _selectedMonthKey,
      type: _filterType,
      categoryId: _filterCategoryId,
      searchQuery: _searchQuery,
    );
  }
}
