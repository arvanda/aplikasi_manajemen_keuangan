import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/widgets/error_banner_widget.dart';
import '../../01_auth/viewmodel/account_viewmodel.dart';
import '../../02_transactions/data/category_model.dart';
import '../../02_transactions/viewmodel/transaction_viewmodel.dart';
import '../../03_budgets/viewmodel/budget_viewmodel.dart';
import '../viewmodel/report_viewmodel.dart';

/// Halaman dasbor ringkasan saldo, pemasukan/pengeluaran bulan ini, dan transaksi terbaru.
class DashboardSummaryView extends StatelessWidget {
  const DashboardSummaryView({super.key});

  @override
  Widget build(BuildContext context) {
    final accountVm = context.watch<AccountViewModel>();
    final reportVm = context.watch<ReportViewModel>();
    final txVm = context.watch<TransactionViewModel>();
    final budgetVm = context.watch<BudgetViewModel>();

    final summaryState = reportVm.dashboardState;
    final summary = summaryState.data;
    final activeAccount = accountVm.activeAccount;

    return RefreshIndicator(
      onRefresh: () async {
        final accountId = activeAccount?.id;
        if (accountId == null) return;
        final currentMonthKey = DateFormatter.toPeriod(DateTime.now());
        await Future.wait([
          accountVm.refreshBalance(),
          reportVm.loadDashboardSummary(
            accountId: accountId,
            monthKey: currentMonthKey,
          ),
          txVm.loadTransactions(
            accountId: accountId,
            monthKey: currentMonthKey,
          ),
          budgetVm.loadBudgets(
            accountId: accountId,
            monthKey: currentMonthKey,
          ),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (summaryState.isError)
            ErrorBannerWidget(
              message: summaryState.errorMessage ?? 'Gagal memuat ringkasan.',
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activeAccount?.name ?? 'Dompet Utama',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  const Text('Total Saldo'),
                  const SizedBox(height: 4),
                  Text(
                    CurrencyFormatter.format(
                      summary?.currentBalance ?? accountVm.currentBalance,
                    ),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricTile(
                          label: 'Pemasukan',
                          amount: summary?.monthlyIncome ?? 0,
                          color: AppTheme.incomeColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MetricTile(
                          label: 'Pengeluaran',
                          amount: summary?.monthlyExpense ?? 0,
                          color: AppTheme.expenseColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.transactionForm),
            icon: const Icon(Icons.add),
            label: const Text('Catat Transaksi Baru'),
          ),
          const SizedBox(height: 20),
          Text(
            'Status Anggaran Bulan Ini',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (budgetVm.budgets.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('Belum ada anggaran untuk bulan ini.'),
              ),
            )
          else
            for (final item in budgetVm.budgets.take(3))
              Card(
                child: ListTile(
                  title: Text(item.categoryName),
                  subtitle: LinearProgressIndicator(
                    value: item.usageRatio.clamp(0.0, 1.0),
                    color: item.isExceeded
                        ? AppTheme.expenseColor
                        : Theme.of(context).colorScheme.primary,
                  ),
                  trailing: Text(
                    '${(item.usageRatio * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          const SizedBox(height: 20),
          Text(
            'Transaksi Terbaru',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (txVm.transactions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('Belum ada transaksi pada bulan ini.'),
              ),
            )
          else
            for (final tx in txVm.transactions.take(5))
              Card(
                child: ListTile(
                  title: Text(tx.title),
                  subtitle: Text(
                    '${tx.categoryName ?? 'Kategori'} • ${DateFormatter.formatShort(tx.transactionDate)}',
                  ),
                  trailing: Text(
                    '${tx.type == TransactionType.income ? '+' : '-'}${CurrencyFormatter.format(tx.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: tx.type == TransactionType.income
                          ? AppTheme.incomeColor
                          : AppTheme.expenseColor,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: color)),
          const SizedBox(height: 4),
          Text(
            CurrencyFormatter.format(amount),
            style: TextStyle(fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}
