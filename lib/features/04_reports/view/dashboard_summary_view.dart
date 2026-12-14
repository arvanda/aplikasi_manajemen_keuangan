import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/models/ui_state.dart';
import '../data/report_sqlite_ds.dart';
import '../viewmodel/report_viewmodel.dart';

/// Ringkasan arus kas yang menggunakan data laporan dari SQLite lokal.
///
/// Letakkan halaman ini di bawah [ChangeNotifierProvider] untuk
/// [ReportViewModel].
class DashboardSummaryView extends StatefulWidget {
  final int accountId;

  const DashboardSummaryView({super.key, required this.accountId});

  @override
  State<DashboardSummaryView> createState() => _DashboardSummaryViewState();
}

class _DashboardSummaryViewState extends State<DashboardSummaryView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ReportViewModel>().loadReport(accountId: widget.accountId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ReportViewModel>();
    final state = viewModel.dashboardState;
    final summary = state.data;

    return Scaffold(
      appBar: AppBar(title: const Text('Ringkasan')),
      body: summary == null
          ? _InitialReportState(
              state: state,
              onRetry: () => viewModel.loadReport(
                accountId: widget.accountId,
                force: true,
              ),
            )
          : RefreshIndicator(
              onRefresh: () => viewModel.loadReport(
                accountId: widget.accountId,
                force: true,
              ),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        if (state.isLoading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: LinearProgressIndicator(),
                          ),
                        _PeriodSelector(
                          period: viewModel.selectedPeriod,
                          onPrevious: () => viewModel.changePeriod(
                            accountId: widget.accountId,
                            monthDelta: -1,
                          ),
                          onNext: () => viewModel.changePeriod(
                            accountId: widget.accountId,
                            monthDelta: 1,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _BalanceCard(summary: summary),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _AmountCard(
                                label: 'Pemasukan',
                                amount: summary.monthlyIncome,
                                color: const Color(0xFF15803D),
                                icon: Icons.south_west_rounded,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _AmountCard(
                                label: 'Pengeluaran',
                                amount: summary.monthlyExpense,
                                color: const Color(0xFFC81E1E),
                                icon: Icons.north_east_rounded,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _CashflowBarChart(
                          income: summary.monthlyIncome,
                          expense: summary.monthlyExpense,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Pengeluaran per kategori',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        _CategorySection(
                          reportState: viewModel.monthlyReportState,
                        ),
                        if (state.isError) ...[
                          const SizedBox(height: 16),
                          _InlineError(
                            message: state.errorMessage!,
                            onRetry: () => viewModel.loadReport(
                              accountId: widget.accountId,
                              force: true,
                            ),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _InitialReportState extends StatelessWidget {
  final UiState<DashboardSummary> state;
  final VoidCallback onRetry;

  const _InitialReportState({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (state.isLoading || state.isInitial) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 44),
            const SizedBox(height: 12),
            Text(
              state.errorMessage ?? 'Ringkasan belum dapat dimuat.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CashflowBarChart extends StatelessWidget {
  final double income;
  final double expense;

  const _CashflowBarChart({required this.income, required this.expense});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = income + expense;
    final maxVal = income > expense ? income : expense;
    final incomeRatio = maxVal > 0 ? (income / maxVal).clamp(0.0, 1.0) : 0.0;
    final expenseRatio = maxVal > 0 ? (expense / maxVal).clamp(0.0, 1.0) : 0.0;
    final incomePct = total > 0 ? (income / total * 100).round() : 0;
    final expensePct = total > 0 ? (expense / total * 100).round() : 0;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Grafik Arus Kas',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  total > 0 ? '$incomePct% vs $expensePct%' : 'Belum ada data',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _BarRow(
              label: 'Pemasukan',
              amount: income,
              ratio: incomeRatio,
              color: const Color(0xFF15803D),
            ),
            const SizedBox(height: 12),
            _BarRow(
              label: 'Pengeluaran',
              amount: expense,
              ratio: expenseRatio,
              color: const Color(0xFFC81E1E),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final double amount;
  final double ratio;
  final Color color;

  const _BarRow({
    required this.label,
    required this.amount,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              CurrencyFormatter.format(amount),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 12,
            width: double.infinity,
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: ratio,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  final String period;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _PeriodSelector({
    required this.period,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: 'Bulan sebelumnya',
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text(
          _periodLabel(period),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        IconButton(
          tooltip: 'Bulan berikutnya',
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final DashboardSummary summary;

  const _BalanceCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF0F766E);
    return Semantics(
      label:
          'Saldo saat ini ${CurrencyFormatter.format(summary.currentBalance)}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: primary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Saldo saat ini',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              CurrencyFormatter.format(summary.currentBalance),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Arus kas bersih bulan ini: ${CurrencyFormatter.format(summary.monthlyNet)}',
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountCard extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  const _AmountCard({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 10),
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              CurrencyFormatter.format(amount),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final UiState<MonthlyReport> reportState;

  const _CategorySection({required this.reportState});

  @override
  Widget build(BuildContext context) {
    final report = reportState.data;
    if (report == null || report.expenseByCategory.isEmpty) {
      return const _EmptyMessage(
        icon: Icons.pie_chart_outline_rounded,
        message: 'Belum ada pengeluaran pada bulan ini.',
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final breakdown in report.expenseByCategory) ...[
              _CategoryBreakdownRow(breakdown: breakdown),
              if (breakdown != report.expenseByCategory.last)
                const Divider(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownRow extends StatelessWidget {
  final CategoryBreakdown breakdown;

  const _CategoryBreakdownRow({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final color = Color(breakdown.colorHex);
    return Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: color.withValues(alpha: 0.16),
              child: Icon(Icons.category_outlined, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(breakdown.categoryName)),
            Text(CurrencyFormatter.format(breakdown.totalAmount)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: breakdown.percentage / 100,
                  minHeight: 6,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.14),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('${breakdown.percentage.toStringAsFixed(0)}%'),
          ],
        ),
      ],
    );
  }
}

class _InlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _InlineError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: ListTile(
        leading: Icon(
          Icons.error_outline_rounded,
          color: Theme.of(context).colorScheme.onErrorContainer,
        ),
        title: Text(message),
        trailing: IconButton(
          tooltip: 'Coba lagi',
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyMessage({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            children: [
              Icon(icon, size: 32),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

String _periodLabel(String period) {
  final parsed = DateFormatter.parsePeriod(period);
  const months = [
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
  return '${months[parsed.month - 1]} ${parsed.year}';
}
