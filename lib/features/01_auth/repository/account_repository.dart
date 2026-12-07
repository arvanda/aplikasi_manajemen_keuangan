import '../../../core/error/app_exception.dart';
import '../data/account_model.dart';
import '../data/account_sqlite_ds.dart';

/// Repository untuk validasi bisnis dan pengelolaan akun lokal.
class AccountRepository {
  final AccountSqliteDataSource _dataSource;

  AccountRepository(this._dataSource);

  Future<List<AccountModel>> getAccounts() => _dataSource.getAllAccounts();

  Future<AccountModel> getActiveAccount() async {
    final active = await _dataSource.getActiveAccount();
    if (active == null) {
      throw const NotFoundException('Tidak ada akun lokal yang tersedia.');
    }
    return active;
  }

  Future<AccountModel> createAccount({
    required String name,
    String? email,
    double initialBalance = 0.0,
    bool setAsActive = true,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama akun tidak boleh kosong.');
    }
    if (initialBalance < 0) {
      throw const ValidationException('Saldo awal tidak boleh negatif.');
    }

    final now = DateTime.now();
    final trimmedEmail = email?.trim();
    return _dataSource.insertAccount(
      AccountModel(
        name: trimmedName,
        email: trimmedEmail == null || trimmedEmail.isEmpty
            ? null
            : trimmedEmail,
        initialBalance: initialBalance,
        isActive: setAsActive,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<AccountModel> updateAccount(AccountModel account) async {
    final trimmedName = account.name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException('Nama akun tidak boleh kosong.');
    }
    if (account.initialBalance < 0) {
      throw const ValidationException('Saldo awal tidak boleh negatif.');
    }

    final trimmedEmail = account.email?.trim();
    final isEmailEmpty = trimmedEmail == null || trimmedEmail.isEmpty;

    return _dataSource.updateAccount(
      account.copyWith(
        name: trimmedName,
        email: isEmailEmpty ? null : trimmedEmail,
        clearEmail: isEmailEmpty,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<AccountModel> switchActiveAccount(int accountId) async {
    await _dataSource.setActiveAccount(accountId);
    final account = await _dataSource.getAccountById(accountId);
    if (account == null) {
      throw NotFoundException('Akun dengan ID $accountId tidak ditemukan.');
    }
    return account;
  }

  Future<void> deleteAccount(int accountId) =>
      _dataSource.deleteAccount(accountId);

  Future<double> getCurrentBalance(int accountId) =>
      _dataSource.getCurrentBalance(accountId);
}
