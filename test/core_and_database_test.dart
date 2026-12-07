import 'package:aplikasi_manajemen_keuangan/core/database/app_database.dart';
import 'package:aplikasi_manajemen_keuangan/core/error/app_exception.dart';
import 'package:aplikasi_manajemen_keuangan/core/preferences/theme_preferences.dart';
import 'package:aplikasi_manajemen_keuangan/core/utils/currency_formatter.dart';
import 'package:aplikasi_manajemen_keuangan/core/utils/date_formatter.dart';
import 'package:aplikasi_manajemen_keuangan/features/01_auth/data/account_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/01_auth/repository/account_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/01_auth/viewmodel/account_viewmodel.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/data/category_model.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/data/transaction_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/repository/transaction_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/viewmodel/transaction_viewmodel.dart';
import 'package:aplikasi_manajemen_keuangan/features/03_budgets/data/budget_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/03_budgets/repository/budget_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/03_budgets/viewmodel/budget_viewmodel.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/data/report_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/repository/report_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/viewmodel/report_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDb;
  late ThemePreferences preferences;
  late AccountSqliteDataSource accountDs;
  late TransactionSqliteDataSource transactionDs;
  late BudgetSqliteDataSource budgetDs;
  late ReportSqliteDataSource reportDs;

  late AccountRepository accountRepo;
  late TransactionRepository transactionRepo;
  late BudgetRepository budgetRepo;
  late ReportRepository reportRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final sharedPrefs = await SharedPreferences.getInstance();
    preferences = ThemePreferences(sharedPreferences: sharedPrefs);

    appDb = AppDatabase.forTesting(databaseFactoryFfi);
    await appDb.database;

    accountDs = AccountSqliteDataSource(appDb);
    transactionDs = TransactionSqliteDataSource(appDb);
    budgetDs = BudgetSqliteDataSource(appDb);
    reportDs = ReportSqliteDataSource(appDb);

    accountRepo = AccountRepository(accountDs);
    transactionRepo = TransactionRepository(transactionDs);
    budgetRepo = BudgetRepository(budgetDs, transactionDs);
    reportRepo = ReportRepository(reportDs);
  });

  tearDown(() async {
    await appDb.close();
  });

  group('Core Utilities & Preferences', () {
    test('CurrencyFormatter memformat dan mengurai nominal Rupiah', () {
      expect(CurrencyFormatter.tryParse('Rp 150.000'), 150000);
      expect(CurrencyFormatter.tryParse('1.250.000,50'), 1250000.5);
      expect(CurrencyFormatter.tryParse('   '), isNull);

      final formatted = CurrencyFormatter.format(250000);
      expect(formatted, contains('Rp'));
      expect(formatted, contains('250.000'));
    });

    test('DateFormatter memvalidasi format periode YYYY-MM dan batas bulan', () {
      expect(DateFormatter.toPeriod(DateTime(2026, 5, 19)), '2026-05');
      expect(DateFormatter.startOfPeriod('2026-12'), DateTime(2026, 12, 1));
      expect(
        DateFormatter.endOfPeriodExclusive('2026-12'),
        DateTime(2027, 1, 1),
      );
      expect(
        () => DateFormatter.parsePeriod('2026-13'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => DateFormatter.parsePeriod('12-2026'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('ThemePreferences menyimpan dan membaca ThemeMode', () async {
      expect(await preferences.getThemeMode(), ThemeMode.system);
      await preferences.setThemeMode(ThemeMode.dark);
      expect(await preferences.getThemeMode(), ThemeMode.dark);
    });
  });

  group('Database Seeding, Foreign Keys & Account Operations', () {
    test('Melakukan seed akun default, kategori default, dan mengaktifkan FK', () async {
      final db = await appDb.database;
      final fkStatus = await db.rawQuery('PRAGMA foreign_keys');
      expect(fkStatus.first['foreign_keys'], 1);

      final accounts = await accountRepo.getAccounts();
      expect(accounts, hasLength(1));
      expect(accounts.first.name, 'Dompet Utama');
      expect(accounts.first.isActive, isTrue);

      final expenseCategories = await transactionRepo.getCategories(
        type: TransactionType.expense,
      );
      final incomeCategories = await transactionRepo.getCategories(
        type: TransactionType.income,
      );
      expect(expenseCategories, hasLength(8));
      expect(incomeCategories, hasLength(6));
    });

    test('Mendukung buat/ganti akun dan menolak penghapusan akun terakhir', () async {
      final defaultAccount = await accountRepo.getActiveAccount();
      final second = await accountRepo.createAccount(
        name: 'Tabungan BCA',
        initialBalance: 1000000,
        setAsActive: true,
      );

      final active = await accountRepo.getActiveAccount();
      expect(active.id, second.id);
      expect(await accountRepo.getCurrentBalance(second.id!), 1000000);

      await accountRepo.switchActiveAccount(defaultAccount.id!);
      expect((await accountRepo.getActiveAccount()).id, defaultAccount.id);

      await accountRepo.deleteAccount(second.id!);
      expect(
        () => accountRepo.deleteAccount(defaultAccount.id!),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('Transactions, Categories & Validation', () {
    test('Mendukung CRUD, filter periode YYYY-MM, dan validasi nominal > 0', () async {
      final account = await accountRepo.getActiveAccount();
      final expenseCats = await transactionRepo.getCategories(
        type: TransactionType.expense,
      );
      final incomeCats = await transactionRepo.getCategories(
        type: TransactionType.income,
      );

      // Nominal <= 0 ditolak
      expect(
        () => transactionRepo.createTransaction(
          accountId: account.id!,
          categoryId: expenseCats.first.id!,
          type: TransactionType.expense,
          amount: 0,
          title: 'Nominal Nol',
          transactionDate: DateTime(2026, 12, 5),
        ),
        throwsA(isA<ValidationException>()),
      );

      // Kategori tidak cocok dengan tipe transaksi ditolak
      expect(
        () => transactionRepo.createTransaction(
          accountId: account.id!,
          categoryId: incomeCats.first.id!,
          type: TransactionType.expense,
          amount: 50000,
          title: 'Tipe Salah',
          transactionDate: DateTime(2026, 12, 5),
        ),
        throwsA(isA<ValidationException>()),
      );

      final incomeTx = await transactionRepo.createTransaction(
        accountId: account.id!,
        categoryId: incomeCats.first.id!,
        type: TransactionType.income,
        amount: 5000000,
        title: 'Gaji Desember',
        transactionDate: DateTime(2026, 12, 1),
      );

      final foodTx = await transactionRepo.createTransaction(
        accountId: account.id!,
        categoryId: expenseCats.first.id!,
        type: TransactionType.expense,
        amount: 75000,
        title: 'Makan Siang',
        note: 'Nasi padang',
        transactionDate: DateTime(2026, 12, 6),
      );

      expect(foodTx.categoryName, expenseCats.first.name);
      expect(await accountRepo.getCurrentBalance(account.id!), 4925000);

      final decTransactions = await transactionRepo.getTransactions(
        accountId: account.id!,
        period: '2026-12',
        searchQuery: 'padang',
      );
      expect(decTransactions, hasLength(1));
      expect(decTransactions.first.id, foodTx.id);

      await transactionRepo.updateTransaction(foodTx.copyWith(amount: 100000));
      expect(await accountRepo.getCurrentBalance(account.id!), 4900000);

      // Menghapus kategori yang masih dipakai transaksi ditolak oleh FOREIGN KEY RESTRICT
      expect(
        () => transactionRepo.deleteCategory(incomeCats.first.id!),
        throwsA(isA<ValidationException>()),
      );

      await transactionRepo.deleteTransaction(incomeTx.id!);
      expect(await accountRepo.getCurrentBalance(account.id!), -100000);
    });
  });

  group('Budgets & Reports Aggregation (YYYY-MM)', () {
    test('Melacak progres anggaran dan agregasi laporan bulanan', () async {
      final account = await accountRepo.getActiveAccount();
      final foodCat = (await transactionRepo.getCategories(
        type: TransactionType.expense,
      )).first;
      final salaryCat = (await transactionRepo.getCategories(
        type: TransactionType.income,
      )).first;

      await budgetRepo.saveBudget(
        accountId: account.id!,
        categoryId: foodCat.id!,
        amountLimit: 500000,
        period: '2026-12',
      );

      expect(
        () => budgetRepo.saveBudget(
          accountId: account.id!,
          categoryId: foodCat.id!,
          amountLimit: 600000,
          period: '2026-12',
        ),
        throwsA(isA<DuplicateDataException>()),
      );

      await transactionRepo.createTransaction(
        accountId: account.id!,
        categoryId: salaryCat.id!,
        type: TransactionType.income,
        amount: 3000000,
        title: 'Gaji',
        transactionDate: DateTime(2026, 12, 2),
      );
      await transactionRepo.createTransaction(
        accountId: account.id!,
        categoryId: foodCat.id!,
        type: TransactionType.expense,
        amount: 450000,
        title: 'Belanja Dapur',
        transactionDate: DateTime(2026, 12, 3),
      );
      await transactionRepo.createTransaction(
        accountId: account.id!,
        categoryId: foodCat.id!,
        type: TransactionType.expense,
        amount: 200000,
        title: 'Makan November',
        transactionDate: DateTime(2026, 11, 20),
      );

      final budgets = await budgetRepo.getBudgetsWithProgress(
        accountId: account.id!,
        period: '2026-12',
      );
      expect(budgets, hasLength(1));
      expect(budgets.first.spentAmount, 450000);
      expect(budgets.first.remainingAmount, 50000);
      expect(budgets.first.isNearLimit, isTrue);
      expect(budgets.first.isExceeded, isFalse);

      final summary = await reportRepo.getDashboardSummary(
        accountId: account.id!,
        period: '2026-12',
      );
      expect(summary.currentBalance, 2350000);
      expect(summary.monthlyIncome, 3000000);
      expect(summary.monthlyExpense, 450000);
      expect(summary.monthlyNet, 2550000);
      expect(summary.monthlyTransactionCount, 2);

      final report = await reportRepo.getMonthlyReport(
        accountId: account.id!,
        period: '2026-12',
      );
      expect(report.expenseByCategory, hasLength(1));
      expect(report.expenseByCategory.first.percentage, closeTo(100.0, 0.01));
    });
  });

  group('ViewModels MVVM Integration', () {
    test('ViewModel berkoordinasi melalui Repository dengan bersih', () async {
      final accountVm = AccountViewModel(accountRepo, preferences);
      final txVm = TransactionViewModel(transactionRepo);
      final budgetVm = BudgetViewModel(budgetRepo);
      final reportVm = ReportViewModel(reportRepo);

      await accountVm.initialize();
      expect(accountVm.accountsState.isSuccess, isTrue);
      final accountId = accountVm.activeAccount!.id!;

      await txVm.loadCategories();
      final expenseCat = txVm.categoriesByType(TransactionType.expense).first;

      final added = await txVm.addTransaction(
        accountId: accountId,
        categoryId: expenseCat.id!,
        type: TransactionType.expense,
        amount: 120000,
        title: 'Kopi & Snack',
        transactionDate: DateTime(2026, 12, 7),
      );
      expect(added, isTrue);
      expect(txVm.transactionsState.isSuccess, isTrue);
      expect(txVm.transactions, hasLength(1));

      await budgetVm.saveBudget(
        accountId: accountId,
        categoryId: expenseCat.id!,
        amountLimit: 100000,
        period: '2026-12',
      );
      expect(budgetVm.budgets.first.isExceeded, isTrue);

      await reportVm.loadMonthlyReport(
        accountId: accountId,
        period: '2026-12',
      );
      expect(reportVm.monthlyReportState.isSuccess, isTrue);
      expect(reportVm.monthlyReportState.data?.totalExpense, 120000);
    });
  });
}
