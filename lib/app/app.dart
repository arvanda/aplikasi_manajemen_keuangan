import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/preferences/theme_preferences.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../features/01_auth/data/account_sqlite_ds.dart';
import '../features/01_auth/repository/account_repository.dart';
import '../features/01_auth/viewmodel/account_viewmodel.dart';
import '../features/02_transactions/data/transaction_sqlite_ds.dart';
import '../features/02_transactions/repository/transaction_repository.dart';
import '../features/02_transactions/view/transaction_list_view.dart';
import '../features/02_transactions/viewmodel/transaction_viewmodel.dart';
import '../features/03_budgets/data/budget_sqlite_ds.dart';
import '../features/03_budgets/repository/budget_repository.dart';
import '../features/03_budgets/view/budget_list_view.dart';
import '../features/03_budgets/viewmodel/budget_viewmodel.dart';
import '../features/04_reports/data/report_sqlite_ds.dart';
import '../features/04_reports/repository/report_repository.dart';
import '../features/04_reports/view/dashboard_summary_view.dart';
import '../features/04_reports/view/monthly_report_view.dart';
import '../features/04_reports/viewmodel/report_viewmodel.dart';
import 'routes.dart';


class FinanceApp extends StatelessWidget {
  final AppDatabase? database;
  final ThemePreferences? preferences;

  const FinanceApp({super.key, this.database, this.preferences});

  @override
  Widget build(BuildContext context) {
    final db = database ?? AppDatabase.instance;
    final prefs = preferences ?? ThemePreferences();

    final accountDs = AccountSqliteDataSource(db);
    final transactionDs = TransactionSqliteDataSource(db);
    final budgetDs = BudgetSqliteDataSource(db);
    final reportDs = ReportSqliteDataSource(db);

    final accountRepo = AccountRepository(accountDs);
    final transactionRepo = TransactionRepository(transactionDs);
    final budgetRepo = BudgetRepository(budgetDs, transactionDs);
    final reportRepo = ReportRepository(reportDs);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AccountViewModel(accountRepo, prefs)..initialize(),
        ),
        ChangeNotifierProvider(
          create: (_) => TransactionViewModel(transactionRepo),
        ),
        ChangeNotifierProvider(create: (_) => BudgetViewModel(budgetRepo)),
        ChangeNotifierProvider(create: (_) => ReportViewModel(reportRepo)),
      ],
      child: Consumer<AccountViewModel>(
        builder: (context, accountVm, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: accountVm.themeMode,
            initialRoute: AppRoutes.login,
            onGenerateRoute: AppRoutes.onGenerateRoute,
          );
        },
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  int? _loadedAccountId;

  static const _titles = ['Dasbor', 'Transaksi', 'Anggaran', 'Laporan'];

  void _syncAccountData(int? accountId) {
    if (accountId == null || accountId == _loadedAccountId) return;
    _loadedAccountId = accountId;
    final monthKey = DateFormatter.toPeriod(DateTime.now());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TransactionViewModel>()
        ..loadCategories()
        ..loadTransactions(accountId: accountId, monthKey: monthKey);
      context.read<BudgetViewModel>().loadBudgets(
        accountId: accountId,
        monthKey: monthKey,
      );
      context.read<ReportViewModel>()
        ..loadDashboardSummary(accountId: accountId, period: monthKey)
        ..loadMonthlyReport(accountId: accountId, period: monthKey);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accountVm = context.watch<AccountViewModel>();
    final accountId = accountVm.activeAccount?.id ?? 1;
    _syncAccountData(accountVm.activeAccount?.id);

    final pages = [
      DashboardSummaryView(accountId: accountId),
      const TransactionListView(),
      const BudgetListView(),
      MonthlyReportView(accountId: accountId),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          IconButton(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.accountProfile),
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profil Akun',
          ),
          IconButton(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Pengaturan',
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dasbor',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Transaksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Anggaran',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Laporan',
          ),
        ],
      ),
    );
  }
}