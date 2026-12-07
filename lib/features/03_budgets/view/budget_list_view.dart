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
import '../viewmodel/budget_viewmodel.dart';

/// Halaman daftar anggaran bulanan (`YYYY-MM`) beserta progres pemakaiannya.
class BudgetListView extends StatefulWidget {
  const BudgetListView({super.key});

  @override
  State<BudgetListView> createState() => _BudgetListViewState();
}

class _BudgetListViewState extends State<BudgetListView> {
  DateTime _selectedMonth = DateTime.now();

  String get _monthKey => DateFormatter.toPeriod(_selectedMonth);

  Future<void> _reload() async {
    final accountId = context.read<AccountViewModel>().activeAccount?.id;
    if (accountId == null) return;
    await context.read<BudgetViewModel>().loadBudgets(
      accountId: accountId,
      monthKey: _monthKey,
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
    final vm = context.watch<BudgetViewModel>();
    final state = vm.budgetsState;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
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
          ),
          if (vm.budgets.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total Terpakai'),
                          Text(
                            CurrencyFormatter.format(vm.totalSpent),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Total Batas'),
                          Text(
                            CurrencyFormatter.format(vm.totalLimit),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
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
                    message: state.errorMessage ?? 'Gagal memuat anggaran.',
                    onRetry: _reload,
                  );
                }
                if (vm.budgets.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.pie_chart_outline,
                    title: 'Belum ada anggaran',
                    subtitle: 'Atur batas pengeluaran kategori untuk bulan ini.',
                    action: FilledButton.icon(
                      onPressed: () =>
                          Navigator.of(context).pushNamed(AppRoutes.budgetForm),
                      icon: const Icon(Icons.add),
                      label: const Text('Buat Anggaran'),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 88),
                  itemCount: vm.budgets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = vm.budgets[index];
                    final progressColor = item.isExceeded
                        ? AppTheme.expenseColor
                        : item.isNearLimit
                        ? Colors.orange
                        : Theme.of(context).colorScheme.primary;

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.budgetForm, arguments: item),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.categoryName,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () async {
                                      final id = item.budget.id;
                                      if (id == null) return;
                                      final confirm = await showConfirmDialog(
                                        context,
                                        title: 'Hapus Anggaran',
                                        message:
                                            'Hapus anggaran "${item.categoryName}"?',
                                      );
                                      if (confirm) await vm.deleteBudget(id);
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: item.usageRatio.clamp(0.0, 1.0),
                                color: progressColor,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Terpakai: ${CurrencyFormatter.format(item.spentAmount)}',
                                  ),
                                  Text(
                                    'Batas: ${CurrencyFormatter.format(item.budget.amountLimit)}',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.isExceeded
                                    ? 'Melebihi batas ${CurrencyFormatter.format(item.spentAmount - item.budget.amountLimit)}'
                                    : 'Sisa: ${CurrencyFormatter.format(item.remainingAmount)}',
                                style: TextStyle(
                                  color: progressColor,
                                  fontWeight: FontWeight.w600,
                                ),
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
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.budgetForm),
        child: const Icon(Icons.add),
      ),
    );
  }
}
