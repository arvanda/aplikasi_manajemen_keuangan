import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/error_banner_widget.dart';
import '../../01_auth/viewmodel/account_viewmodel.dart';
import '../data/report_sqlite_ds.dart';
import '../viewmodel/report_viewmodel.dart';

/// Halaman laporan keuangan bulanan berdasarkan `monthKey` (`YYYY-MM`).
class MonthlyReportView extends StatefulWidget {
  const MonthlyReportView({super.key});

  @override
  State<MonthlyReportView> createState() => _MonthlyReportViewState();
}

class _MonthlyReportViewState extends State<MonthlyReportView> {
  DateTime _selectedMonth = DateTime.now();

  String get _monthKey => DateFormatter.toPeriod(_selectedMonth);

  Future<void> _reload() async {
    final accountId = context.read<AccountViewModel>().activeAccount?.id;
    if (accountId == null) return;
    await context.read<ReportViewModel>().loadMonthlyReport(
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
    final vm = context.watch<ReportViewModel>();
    final state = vm.monthlyReportState;
    final report = state.data;

    return Column(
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
        Expanded(
          child: Builder(
            builder: (context) {
              if (state.isLoading && report == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state.isError) {
                return ErrorBannerWidget(
                  message: state.errorMessage ?? 'Gagal memuat laporan.',
                  onRetry: _reload,
                );
              }
              if (report == null ||
                  (report.totalIncome == 0 && report.totalExpense == 0)) {
                return const EmptyStateWidget(
                  icon: Icons.bar_chart_outlined,
                  title: 'Belum ada data laporan',
                  subtitle: 'Tambahkan transaksi untuk melihat laporan bulanan.',
                );
              }

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _SummaryRow(
                            label: 'Total Pemasukan',
                            value: CurrencyFormatter.format(report.totalIncome),
                            color: AppTheme.incomeColor,
                          ),
                          const Divider(height: 20),
                          _SummaryRow(
                            label: 'Total Pengeluaran',
                            value: CurrencyFormatter.format(
                              report.totalExpense,
                            ),
                            color: AppTheme.expenseColor,
                          ),
                          const Divider(height: 20),
                          _SummaryRow(
                            label: 'Arus Kas Bersih',
                            value: CurrencyFormatter.format(report.netCashflow),
                            color: report.netCashflow >= 0
                                ? AppTheme.incomeColor
                                : AppTheme.expenseColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Rincian Pengeluaran per Kategori',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (report.expenseByCategory.isEmpty)
                    const Text('Tidak ada pengeluaran pada bulan ini.')
                  else
                    for (final item in report.expenseByCategory)
                      _BreakdownCard(item: item, color: AppTheme.expenseColor),
                  const SizedBox(height: 16),
                  Text(
                    'Rincian Pemasukan per Kategori',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (report.incomeByCategory.isEmpty)
                    const Text('Tidak ada pemasukan pada bulan ini.')
                  else
                    for (final item in report.incomeByCategory)
                      _BreakdownCard(item: item, color: AppTheme.incomeColor),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  final CategoryBreakdown item;
  final Color color;

  const _BreakdownCard({required this.item, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item.categoryName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${CurrencyFormatter.format(item.totalAmount)} (${item.percentage.toStringAsFixed(1)}%)',
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (item.percentage / 100).clamp(0.0, 1.0),
              color: color,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      ),
    );
  }
}
