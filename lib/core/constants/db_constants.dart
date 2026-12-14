/// Nama database, tabel, dan kolom SQLite yang selaras dengan MySQL `manajemen_aplikasi_keuangan`.
abstract final class DbConstants {
  static const String databaseName = 'manajemen_aplikasi_keuangan.db';
  static const int databaseVersion = 1;

  // Nama tabel
  static const String tableAccounts = 'accounts';
  static const String tableCategories = 'categories';
  static const String tableTransactions = 'transactions';
  static const String tableBudgets = 'budgets';

  // Kolom umum
  static const String colId = 'id';
  static const String colCreatedAt = 'created_at';
  static const String colUpdatedAt = 'updated_at';

  // Kolom tabel accounts
  static const String colAccountName = 'name';
  static const String colAccountEmail = 'email';
  static const String colAccountInitialBalance = 'initial_balance';
  static const String colAccountIsActive = 'is_active';

  // Kolom tabel categories
  static const String colCategoryName = 'name';
  static const String colCategoryType = 'type';
  static const String colCategoryIconName = 'icon_name';
  static const String colCategoryColorHex = 'color_hex';
  static const String colCategoryIsDefault = 'is_default';

  // Kolom tabel transactions
  static const String colAccountId = 'account_id';
  static const String colCategoryId = 'category_id';
  static const String colTransactionType = 'type';
  static const String colTransactionAmount = 'amount';
  static const String colTransactionTitle = 'title';
  static const String colTransactionNote = 'note';
  static const String colTransactionDate = 'transaction_date';

  // Kolom tabel budgets (format bulan: YYYY-MM)
  static const String colBudgetAmountLimit = 'amount_limit';
  static const String colBudgetMonthKey = 'month_key';
  static const String colBudgetNote = 'note';
}
