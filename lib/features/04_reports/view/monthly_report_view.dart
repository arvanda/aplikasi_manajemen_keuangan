import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/models/ui_state.dart';
import '../../02_transactions/data/category_model.dart';
import '../../02_transactions/data/transaction_model.dart';
import '../data/report_sqlite_ds.dart';
import '../viewmodel/report_viewmodel.dart';

/// Laporan bulanan dengan ringkasan, rincian kategori, dan pencarian lokal.
///
/// Letakkan halaman ini di bawah [ChangeNotifierProvider] untuk
/// [ReportViewModel].
class MonthlyReportView extends StatefulWidget {
  final int accountId;

  const MonthlyReportView({super.key, required this.accountId});

  @override
  State<MonthlyReportView> createState() => _MonthlyReportViewState();
}

class _MonthlyReportViewState extends State<MonthlyReportView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reports = context.read<ReportViewModel>();
      _searchController.text = reports.searchQuery;
      reports.loadReport(accountId: widget.accountId);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ReportViewModel>();
    final state = viewModel.monthlyReportState;
    final report = state.data;

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Bulanan')),
      body: report == null
          ? _InitialState(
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
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (state.isLoading) const LinearProgressIndicator(),
                  if (state.isLoading) const SizedBox(height: 12),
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
                  const SizedBox(height: 16),
                  _ReportOverview(report: report),
                  if (state.isEmpty) ...[
                    const SizedBox(height: 16),
                    const _EmptyReportMessage(),
                  ] else ...[
                    const SizedBox(height: 24),
                    _BreakdownSection(
                      title: 'Rincian pengeluaran',
                      breakdowns: report.expenseByCategory,
                      emptyMessage: 'Belum ada pengeluaran pada bulan ini.',
                    ),
                    const SizedBox(height: 20),
                    _BreakdownSection(
                      title: 'Rincian pemasukan',
                      breakdowns: report.incomeByCategory,
                      emptyMessage: 'Belum ada pemasukan pada bulan ini.',
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    'Cari transaksi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Cari transaksi atau catatan',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: viewModel.searchQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian',
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchController.clear();
                                viewModel.updateSearchQuery(
                                  accountId: widget.accountId,
                                  query: '',
                                );
                              },
                            ),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (query) {
                      viewModel.updateSearchQuery(
                        accountId: widget.accountId,
                        query: query,
                      );
                    },
                  ),
                  if (viewModel.searchQuery.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _SearchResults(
                      state: viewModel.searchState,
                      onRetry: () => viewModel.updateSearchQuery(
                        accountId: widget.accountId,
                        query: viewModel.searchQuery,
                      ),
                    ),
                  ],
                  if (state.isError) ...[
                    const SizedBox(height: 16),
                    _ErrorMessage(
                      message: state.errorMessage!,
                      onRetry: () => viewModel.loadReport(
                        accountId: widget.accountId,
                        force: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _InitialState extends StatelessWidget {
  final UiState<MonthlyReport> state;
  final VoidCallback onRetry;

  const _InitialState({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (state.isInitial || state.isLoading) {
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
              state.errorMessage ?? 'Laporan belum dapat dimuat.',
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

class _ReportOverview extends StatelessWidget {
  final MonthlyReport report;

  const _ReportOverview({required this.report});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _OverviewRow(
              label: 'Total pemasukan',
              amount: report.totalIncome,
              color: const Color(0xFF15803D),
              icon: Icons.south_west_rounded,
            ),
            const Divider(height: 24),
            _OverviewRow(
              label: 'Total pengeluaran',
              amount: report.totalExpense,
              color: const Color(0xFFC81E1E),
              icon: Icons.north_east_rounded,
            ),
            const Divider(height: 24),
            _OverviewRow(
              label: 'Saldo bersih',
              amount: report.netCashflow,
              color: const Color(0xFF0F766E),
              icon: Icons.account_balance_wallet_outlined,
              emphasized: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewRow extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final IconData icon;
  final bool emphasized;

  const _OverviewRow({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        Text(
          CurrencyFormatter.format(amount),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: emphasized ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _BreakdownSection extends StatelessWidget {
  final String title;
  final List<CategoryBreakdown> breakdowns;
  final String emptyMessage;

  const _BreakdownSection({
    required this.title,
    required this.breakdowns,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (breakdowns.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(emptyMessage),
            ),
          )
        else
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final item in breakdowns) ...[
                    _BreakdownRow(item: item),
                    if (item != breakdowns.last) const Divider(height: 20),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final CategoryBreakdown item;

  const _BreakdownRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final color = Color(item.colorHex);
    return Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(Icons.category_outlined, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(item.categoryName)),
            Text(CurrencyFormatter.format(item.totalAmount)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: item.percentage / 100,
                  minHeight: 6,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.14),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('${item.percentage.toStringAsFixed(0)}%'),
          ],
        ),
      ],
    );
  }
}

class _SearchResults extends StatelessWidget {
  final UiState<List<TransactionModel>> state;
  final VoidCallback onRetry;

  const _SearchResults({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    if (state.isLoading && !state.hasData) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (state.isError) {
      return _ErrorMessage(message: state.errorMessage!, onRetry: onRetry);
    }

    final transactions = state.data ?? const <TransactionModel>[];
    if (transactions.isEmpty) {
      return const Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(Icons.search_off_rounded, size: 32),
              SizedBox(height: 8),
              Text(
                'Tidak ada transaksi yang cocok pada periode ini.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (final transaction in transactions) ...[
            _TransactionResult(transaction: transaction),
            if (transaction != transactions.last) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _TransactionResult extends StatelessWidget {
  final TransactionModel transaction;

  const _TransactionResult({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final color = isIncome ? const Color(0xFF15803D) : const Color(0xFFC81E1E);
    final prefix = isIncome ? '+' : '-';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.14),
        child: Icon(
          isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
          color: color,
        ),
      ),
      title: Text(transaction.title),
      subtitle: Text(
        [
          transaction.categoryName ?? 'Tanpa kategori',
          DateFormatter.formatMedium(transaction.transactionDate),
          if (transaction.note?.isNotEmpty ?? false) transaction.note!,
        ].join(' • '),
      ),
      trailing: Text(
        '$prefix${CurrencyFormatter.format(transaction.amount)}',
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _EmptyReportMessage extends StatelessWidget {
  const _EmptyReportMessage();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.receipt_long_outlined, size: 40),
            const SizedBox(height: 12),
            Text(
              'Belum ada transaksi pada periode ini.',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            const Text(
              'Tambah transaksi untuk melihat ringkasan pemasukan dan pengeluaran.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorMessage({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.errorContainer,
      child: ListTile(
        leading: const Icon(Icons.error_outline_rounded),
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
