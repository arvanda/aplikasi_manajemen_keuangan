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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => _changeMonth(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                        style: IconButton.styleFrom(
                          foregroundColor: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        DateFormatter.formatPeriodLabel(_monthKey),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      IconButton(
                        onPressed: () => _changeMonth(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                        style: IconButton.styleFrom(
                          foregroundColor: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari judul atau catatan...',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.35,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.4,
                        ),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colorScheme.primary,
                        width: 1.5,
                      ),
                    ),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchController.clear();
                              _reload();
                            },
                          ),
                  ),
                  onSubmitted: (_) => _reload(),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Semua'),
                        selected: _selectedType == null,
                        showCheckmark: false,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onSelected: (_) {
                          setState(() => _selectedType = null);
                          _reload();
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Pengeluaran'),
                        selected: _selectedType == TransactionType.expense,
                        showCheckmark: false,
                        selectedColor: AppTheme.expenseColor.withValues(
                          alpha: 0.14,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedType == TransactionType.expense
                              ? AppTheme.expenseColor
                              : colorScheme.onSurface,
                          fontWeight: _selectedType == TransactionType.expense
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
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
                        showCheckmark: false,
                        selectedColor: AppTheme.incomeColor.withValues(
                          alpha: 0.14,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedType == TransactionType.income
                              ? AppTheme.incomeColor
                              : colorScheme.onSurface,
                          fontWeight: _selectedType == TransactionType.income
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
                  itemCount: txVm.transactions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final tx = txVm.transactions[index];
                    final isIncome = tx.type == TransactionType.income;
                    final color = isIncome
                        ? AppTheme.incomeColor
                        : AppTheme.expenseColor;
                    final prefix = isIncome ? '+' : '-';

                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      color: colorScheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(context).pushNamed(
                          AppRoutes.transactionForm,
                          arguments: tx,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isIncome
                                      ? Icons.arrow_downward_rounded
                                      : Icons.arrow_upward_rounded,
                                  color: color,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${tx.categoryName ?? 'Kategori'} • ${DateFormatter.formatShort(tx.transactionDate)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$prefix${CurrencyFormatter.format(tx.amount)}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: colorScheme.onSurfaceVariant,
                                  size: 20,
                                ),
                                visualDensity: VisualDensity.compact,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () =>
            Navigator.of(context).pushNamed(AppRoutes.transactionForm),
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}
