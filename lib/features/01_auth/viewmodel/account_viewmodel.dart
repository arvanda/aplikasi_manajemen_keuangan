import 'package:flutter/material.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/preferences/theme_preferences.dart';
import '../../../shared/models/ui_state.dart';
import '../data/account_model.dart';
import '../repository/account_repository.dart';

/// ViewModel untuk mengelola akun aktif, daftar dompet, saldo, dan tema.
class AccountViewModel extends ChangeNotifier {
  final AccountRepository _repository;
  final ThemePreferences _preferences;

  AccountViewModel(this._repository, this._preferences);

  UiState<List<AccountModel>> _accountsState = const UiState.initial();
  AccountModel? _activeAccount;
  double _currentBalance = 0.0;
  ThemeMode _themeMode = ThemeMode.system;
  String? _actionError;

  UiState<List<AccountModel>> get accountsState => _accountsState;
  List<AccountModel> get accounts => _accountsState.data ?? const [];
  AccountModel? get activeAccount => _activeAccount;
  double get currentBalance => _currentBalance;
  ThemeMode get themeMode => _themeMode;
  String? get actionError => _actionError;

  Future<void> initialize() async {
    _accountsState = UiState.loading(previousData: _accountsState.data);
    _actionError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.getActiveAccount(),
        _repository.getAccounts(),
        _preferences.getThemeMode(),
      ]);

      _activeAccount = results[0] as AccountModel;
      final accountList = results[1] as List<AccountModel>;
      _themeMode = results[2] as ThemeMode;

      if (_activeAccount?.id != null) {
        _currentBalance = await _repository.getCurrentBalance(
          _activeAccount!.id!,
        );
      }

      _accountsState = accountList.isEmpty
          ? const UiState.empty()
          : UiState.success(accountList);
    } on AppException catch (e) {
      _accountsState = UiState.error(
        e.message,
        previousData: _accountsState.data,
      );
    } catch (e) {
      _accountsState = UiState.error(
        'Terjadi kesalahan saat memuat akun: $e',
        previousData: _accountsState.data,
      );
    }
    notifyListeners();
  }

  Future<void> refreshBalance() async {
    final accountId = _activeAccount?.id;
    if (accountId == null) return;
    try {
      _currentBalance = await _repository.getCurrentBalance(accountId);
      notifyListeners();
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
    }
  }

  Future<bool> createAccount({
    required String name,
    String? email,
    double initialBalance = 0.0,
    bool setAsActive = true,
  }) async {
    _actionError = null;
    try {
      await _repository.createAccount(
        name: name,
        email: email,
        initialBalance: initialBalance,
        setAsActive: setAsActive,
      );
      await initialize();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateAccount(AccountModel account) async {
    _actionError = null;
    try {
      await _repository.updateAccount(account);
      await initialize();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> switchActiveAccount(int accountId) async {
    _actionError = null;
    try {
      _activeAccount = await _repository.switchActiveAccount(accountId);
      _currentBalance = await _repository.getCurrentBalance(accountId);
      final list = await _repository.getAccounts();
      _accountsState = UiState.success(list);
      notifyListeners();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteAccount(int accountId) async {
    _actionError = null;
    if (accounts.length <= 1) {
      _actionError = 'Minimal harus tersisa satu dompet atau profil aktif.';
      notifyListeners();
      return false;
    }
    try {
      await _repository.deleteAccount(accountId);
      await initialize();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }
  /// Menghapus seluruh dompet/profil lokal & membuat ulang profil default kosong (untuk Hapus Akun Permanen).
  Future<bool> resetAllLocalAccounts() async {
    _actionError = null;
    try {
      // Buat profil default baru terlebih dahulu agar repository tetap valid
      await _repository.createAccount(
        name: 'Dompet Utama',
        email: null,
        initialBalance: 0.0,
        setAsActive: true,
      );

      final all = await _repository.getAccounts();
      // Hapus semua akun lama kecuali yang baru saja dibuat (id terakhir)
      final defaultAccount = all.last;
      for (final acc in all) {
        if (acc.id != null && acc.id != defaultAccount.id) {
          await _repository.deleteAccount(acc.id!);
        }
      }

      await initialize();
      return true;
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    try {
      await _preferences.setThemeMode(mode);
      _themeMode = mode;
      notifyListeners();
    } on AppException catch (e) {
      _actionError = e.message;
      notifyListeners();
    }
  }
}
