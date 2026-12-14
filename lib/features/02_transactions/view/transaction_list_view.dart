import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/error_banner_widget.dart';
import '../../01_auth/viewmodel/account_viewmodel.dart';
import '../../03_budgets/viewmodel/budget_viewmodel.dart';
import '../../04_reports/viewmodel/report_viewmodel.dart';
import '../data/category_model.dart';
import '../viewmodel/transaction_viewmodel.dart';

/// Halaman daftar transaksi dengan filter bulan (`YYYY-MM`), tipe, dan pencarian.
class TransactionListView extends StatefulWidget {
  const TransactionListView({super.key});

  @override
  State<TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<TransactionListView> {
  final _searchController = TextEditingController();
  DateTime _selectedMonth = DateTime.now();
  TransactionType? _selectedType;

  String get _monthKey => DateFormatter.toPeriod(_selectedMonth);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final accountId = context.read<AccountViewModel>().activeAccount?.id;
    if (accountId == null) return;
    await context.read<TransactionViewModel>().loadTransactions(
      accountId: accountId,
      monthKey: _monthKey,
      type: _selectedType,
      searchQuery: _searchController.text,
    );
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final txVm = context.watch<TransactionViewModel>();
    final state = txVm.transactionsState;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      DateFormatter.formatPeriodLabel(_monthKey),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    IconButton(
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari judul atau catatan...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _reload();
                            },
                          ),
                  ),
                  onSubmitted: (_) => _reload(),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Semua'),
                        selected: _selectedType == null,
                        onSelected: (_) {
                          setState(() => _selectedType = null);
                          _reload();
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Pengeluaran'),
                        selected: _selectedType == TransactionType.expense,
                        onSelected: (_) {
                          setState(
                            () => _selectedType = TransactionType.expense,
                          );
                          _reload();
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Pemasukan'),
                        selected: _selectedType == TransactionType.income,
                        onSelected: (_) {
                          setState(
                            () => _selectedType = TransactionType.income,
                          );
                          _reload();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (state.isLoading && !state.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state.isError) {
                  return ErrorBannerWidget(
                    message: state.errorMessage ?? 'Gagal memuat transaksi.',
                    onRetry: _reload,
                  );
                }
                if (txVm.transactions.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum ada transaksi',
                    subtitle: 'Catat pemasukan atau pengeluaran pada bulan ini.',
                    action: FilledButton.icon(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.transactionForm),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah Transaksi'),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: txVm.transactions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final tx = txVm.transactions[index];
                    final isIncome = tx.type == TransactionType.income;
                    final color = isIncome
                        ? AppTheme.incomeColor
                        : AppTheme.expenseColor;
                    final prefix = isIncome ? '+' : '-';

                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.14),
                          child: Icon(
                            isIncome
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                            color: color,
                          ),
                        ),
                        title: Text(tx.title),
                        subtitle: Text(
                          '${tx.categoryName ?? 'Kategori'} • ${DateFormatter.formatShort(tx.transactionDate)}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$prefix${CurrencyFormatter.format(tx.amount)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                if (tx.id == null) return;
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Hapus Transaksi',
                                  message: 'Hapus transaksi "${tx.title}"?',
                                );
                                if (!ok || !context.mounted) return;
                                await txVm.deleteTransaction(tx.id!);
                                if (!context.mounted) return;
                                final accountId = context
                                    .read<AccountViewModel>()
                                    .activeAccount
                                    ?.id;
                                if (accountId != null) {
                                  await context
                                      .read<AccountViewModel>()
                                      .refreshBalance();
                                  if (!context.mounted) return;
                                  await context
                                      .read<BudgetViewModel>()
                                      .loadBudgets(
                                        accountId: accountId,
                                        monthKey: _monthKey,
                                      );
                                  if (!context.mounted) return;
                                  await context
                                      .read<ReportViewModel>()
                                      .loadDashboardSummary(
                                        accountId: accountId,
                                      );
                                }
                              },
                            ),
                          ],
                        ),
                        onTap: () => Navigator.of(context).pushNamed(
                          AppRoutes.transactionForm,
                          arguments: tx,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () =>
            Navigator.of(context).pushNamed(AppRoutes.transactionForm),
        child: const Icon(Icons.add),
      ),
    );
  }
}
