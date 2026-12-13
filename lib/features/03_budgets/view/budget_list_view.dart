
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

/// Halaman daftar anggaran bulanan beserta progres pemakaiannya.
class BudgetListView extends StatefulWidget {
  const BudgetListView({super.key});

  @override
  State<BudgetListView> createState() => _BudgetListViewState();
}

class _BudgetListViewState extends State<BudgetListView> {
  DateTime _selectedMonth = DateTime.now();

  static const List<String> _monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  List<int> get _availableYears {
    final currentYear = DateTime.now().year;

    return List.generate(
      16,
      (index) => currentYear - 10 + index,
    );
  }

  String get _monthKey => DateFormatter.toPeriod(_selectedMonth);

  Future<void> _reload() async {
    final accountId = context.read<AccountViewModel>().activeAccount?.id;

    if (accountId == null) return;

    await context.read<BudgetViewModel>().loadBudgets(
      accountId: accountId,
      monthKey: _monthKey,
    );
  }

  void _changePeriod({int? month, int? year}) {
    setState(() {
      _selectedMonth = DateTime(
        year ?? _selectedMonth.year,
        month ?? _selectedMonth.month,
      );
    });

    _reload();
  }

  void _openBudgetForm({Object? budget}) async {
    final result = await Navigator.of(context).pushNamed(
      AppRoutes.budgetForm,
      arguments: budget,
    );

    if (!mounted) return;

    if (result == true) {
      await _reload();
    }
  }

  Color _categoryColor(int hex) {
    return Color(
      hex <= 0xFFFFFF ? 0xFF000000 | hex : hex,
    );
  }

  IconData _categoryIcon(String name) {
    final value = name.toLowerCase();

    if (value.contains('makan') || value.contains('minum')) {
      return Icons.restaurant_outlined;
    } else if (value.contains('transport')) {
      return Icons.directions_car_outlined;
    } else if (value.contains('belanja')) {
      return Icons.shopping_bag_outlined;
    } else if (value.contains('tagihan') || value.contains('utilitas')) {
      return Icons.receipt_long_outlined;
    } else if (value.contains('kesehatan')) {
      return Icons.medical_services_outlined;
    } else if (value.contains('pendidikan')) {
      return Icons.school_outlined;
    } else if (value.contains('hiburan')) {
      return Icons.movie_outlined;
    }

    return Icons.category_outlined;
  }

  Widget _buildPeriodSelector(
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Periode Anggaran',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                // Dropdown bulan
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bulan',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedMonth.month,
                            isExpanded: true,
                            items: List.generate(
                              _monthNames.length,
                              (index) {
                                return DropdownMenuItem<int>(
                                  value: index + 1,
                                  child: Text(_monthNames[index]),
                                );
                              },
                            ),
                            onChanged: (value) {
                              if (value != null) {
                                _changePeriod(month: value);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Dropdown tahun
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tahun',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedMonth.year,
                            isExpanded: true,
                            items: _availableYears.map((year) {
                              return DropdownMenuItem<int>(
                                value: year,
                                child: Text(year.toString()),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                _changePeriod(year: value);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BudgetViewModel>();
    final state = vm.budgetsState;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final totalRemaining = vm.totalLimit - vm.totalSpent;
    final isOverTotal = totalRemaining < 0;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Pemilihan bulan dan tahun
          _buildPeriodSelector(theme, colorScheme),

          // Isi halaman
          Expanded(
            child: Builder(
              builder: (context) {
                if (state.isLoading && !state.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (state.isError) {
                  return ErrorBannerWidget(
                    message: state.errorMessage ?? 'Gagal memuat anggaran.',
                    onRetry: _reload,
                  );
                }

                if (vm.budgets.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Belum ada anggaran',
                    subtitle:
                        'Mulai atur batas pengeluaran bulanan berdasarkan kategori.',
                    action: FilledButton.icon(
                      onPressed: () => _openBudgetForm(),
                      icon: const Icon(Icons.add),
                      label: const Text('Buat Anggaran'),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  children: [
                    // Ringkasan anggaran
                    _buildSummaryCard(
                      totalLimit: vm.totalLimit,
                      totalSpent: vm.totalSpent,
                      totalRemaining: totalRemaining,
                      isOverTotal: isOverTotal,
                    ),

                    const SizedBox(height: 24),

                    // Judul rincian
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Rincian Anggaran',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          '${vm.budgets.length} kategori',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Daftar kategori
                    ...vm.budgets.map((item) {
                      final progressColor = item.isExceeded
                          ? AppTheme.expenseColor
                          : item.isNearLimit
                              ? Colors.orange
                              : colorScheme.primary;

                      final percentage = item.usageRatio * 100;
                      final categoryColor = _categoryColor(
                        item.categoryColorHex,
                      );

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          elevation: 0,
                          color: colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _openBudgetForm(budget: item),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Nama kategori dan menu hapus
                                  Row(
                                    children: [
                                      Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: categoryColor.withValues(
                                            alpha: 0.13,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Icon(
                                          _categoryIcon(item.categoryName),
                                          color: categoryColor,
                                          size: 23,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.categoryName,
                                              style: theme
                                                  .textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              item.isExceeded
                                                  ? 'Anggaran terlampaui'
                                                  : item.isNearLimit
                                                      ? 'Mendekati batas anggaran'
                                                      : 'Anggaran masih tersedia',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: progressColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus anggaran',
                                        onPressed: () async {
                                          final id = item.budget.id;

                                          if (id == null) return;

                                          final confirm =
                                              await showConfirmDialog(
                                            context,
                                            title: 'Hapus Anggaran',
                                            message:
                                                'Hapus anggaran "${item.categoryName}"?',
                                          );

                                          if (confirm && context.mounted) {
                                            await vm.deleteBudget(id);
                                          }
                                        },
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: colorScheme.error,
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 20),

                                  // Persentase penggunaan
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Penggunaan Anggaran',
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color:
                                              colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        '${percentage.toStringAsFixed(0)}%',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          color: progressColor,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 9),

                                  // Progress bar
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: LinearProgressIndicator(
                                      value: item.usageRatio.clamp(0.0, 1.0),
                                      minHeight: 10,
                                      backgroundColor:
                                          colorScheme.surfaceContainerHighest,
                                      color: progressColor,
                                    ),
                                  ),

                                  const SizedBox(height: 14),

                                  // Pengeluaran dan batas
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Terpakai',
                                              style:
                                                  theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              CurrencyFormatter.format(
                                                item.spentAmount,
                                              ),
                                              style: theme
                                                  .textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              'Batas Anggaran',
                                              style:
                                                  theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              CurrencyFormatter.format(
                                                item.budget.amountLimit,
                                              ),
                                              style: theme
                                                  .textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 12),

                                  // Sisa atau kelebihan anggaran
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: progressColor.withValues(
                                        alpha: 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          item.isExceeded
                                              ? Icons.warning_amber_rounded
                                              : Icons.account_balance_wallet_outlined,
                                          size: 18,
                                          color: progressColor,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            item.isExceeded
                                                ? 'Melebihi batas sebesar ${CurrencyFormatter.format(item.spentAmount - item.budget.amountLimit)}'
                                                : 'Sisa anggaran ${CurrencyFormatter.format(item.remainingAmount)}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: progressColor,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),

      // Tombol tambah anggaran
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openBudgetForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Anggaran'),
      ),
    );
  }

  Widget _buildSummaryCard({
    required double totalLimit,
    required double totalSpent,
    required double totalRemaining,
    required bool isOverTotal,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            colorScheme.primary.withValues(alpha: 0.78),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white,
              ),
              const SizedBox(width: 9),
              Text(
                'Ringkasan Anggaran',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Text(
            'Total Anggaran',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            CurrencyFormatter.format(totalLimit),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: _summaryItem(
                  label: 'Total Terpakai',
                  amount: totalSpent,
                  icon: Icons.trending_up,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _summaryItem(
                  label: isOverTotal ? 'Kelebihan' : 'Sisa Anggaran',
                  amount: totalRemaining.abs(),
                  icon: isOverTotal
                      ? Icons.warning_amber_rounded
                      : Icons.savings_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryItem({
    required String label,
    required double amount,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white70, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            CurrencyFormatter.format(amount),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
