import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../../01_auth/viewmodel/account_viewmodel.dart';
import '../../03_budgets/viewmodel/budget_viewmodel.dart';
import '../../04_reports/viewmodel/report_viewmodel.dart';
import '../data/category_model.dart';
import '../data/transaction_model.dart';
import '../viewmodel/transaction_viewmodel.dart';

/// Form tambah atau ubah transaksi pemasukan/pengeluaran.
class TransactionFormView extends StatefulWidget {
  final TransactionModel? existingTransaction;

  const TransactionFormView({super.key, this.existingTransaction});

  @override
  State<TransactionFormView> createState() => _TransactionFormViewState();
}

class _TransactionFormViewState extends State<TransactionFormView> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late TransactionType _selectedType;
  int? _selectedCategoryId;
  late DateTime _selectedDate;
  bool _isSaving = false;

  bool get _isEditing => widget.existingTransaction != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTransaction;
    _selectedType = existing?.type ?? TransactionType.expense;
    _selectedCategoryId = existing?.categoryId;
    _selectedDate = existing?.transactionDate ?? DateTime.now();
    if (existing != null) {
      _titleController.text = existing.title;
      _amountController.text = existing.amount.toStringAsFixed(0);
      _noteController.text = existing.note ?? '';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TransactionViewModel>().loadCategories();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final accountId = context.read<AccountViewModel>().activeAccount?.id;
    if (accountId == null || _selectedCategoryId == null) return;

    final amount = CurrencyFormatter.tryParse(_amountController.text) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal transaksi harus lebih dari 0.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final txVm = context.read<TransactionViewModel>();
    final ok = _isEditing
        ? await txVm.updateTransaction(
            widget.existingTransaction!.copyWith(
              categoryId: _selectedCategoryId,
              type: _selectedType,
              amount: amount,
              title: _titleController.text.trim(),
              note: _noteController.text.trim(),
              transactionDate: _selectedDate,
            ),
          )
        : await txVm.addTransaction(
            accountId: accountId,
            categoryId: _selectedCategoryId!,
            type: _selectedType,
            amount: amount,
            title: _titleController.text.trim(),
            note: _noteController.text.trim(),
            transactionDate: _selectedDate,
          );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      final monthKey = DateFormatter.toPeriod(_selectedDate);
      await Future.wait([
        context.read<AccountViewModel>().refreshBalance(),
        context.read<BudgetViewModel>().loadBudgets(
          accountId: accountId,
          monthKey: monthKey,
        ),
        context.read<ReportViewModel>().loadDashboardSummary(
          accountId: accountId,
        ),
      ]);
      if (mounted) Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(txVm.actionError ?? 'Gagal menyimpan transaksi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final txVm = context.watch<TransactionViewModel>();
    final categories = txVm.categoriesByType(_selectedType);
    if (categories.isNotEmpty &&
        !categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = categories.first.id;
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final inputDecoration = InputDecoration(
      filled: true,
      fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.error, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          _isEditing ? 'Ubah Transaksi' : 'Tambah Transaksi',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: LoadingOverlay(
        isLoading: _isSaving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              SegmentedButton<TransactionType>(
                style: SegmentedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Pengeluaran'),
                    icon: Icon(Icons.arrow_upward_rounded),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Pemasukan'),
                    icon: Icon(Icons.arrow_downward_rounded),
                  ),
                ],
                selected: {_selectedType},
                onSelectionChanged: (selection) {
                  setState(() {
                    _selectedType = selection.first;
                    _selectedCategoryId = null;
                  });
                },
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<int>(
                initialValue: _selectedCategoryId,
                decoration: inputDecoration.copyWith(
                  labelText: 'Kategori',
                  prefixIcon: const Icon(Icons.category_outlined),
                ),
                items: categories
                    .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _selectedCategoryId = value),
                validator: (v) => v == null ? 'Pilih kategori' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _titleController,
                decoration: inputDecoration.copyWith(
                  labelText: 'Judul Transaksi',
                  prefixIcon: const Icon(Icons.edit_note_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Judul transaksi wajib diisi'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                decoration: inputDecoration.copyWith(
                  labelText: 'Nominal (Rp)',
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: (v) {
                  final amount = CurrencyFormatter.tryParse(v ?? '');
                  if (amount == null || amount <= 0) {
                    return 'Nominal harus lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _pickDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.35,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.calendar_today_rounded,
                          color: colorScheme.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tanggal Transaksi',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormatter.formatMedium(_selectedDate),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: inputDecoration.copyWith(
                  labelText: 'Catatan (Opsional)',
                  prefixIcon: const Icon(Icons.notes_rounded),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _submit,
                child: Text(
                  _isEditing ? 'Simpan Perubahan' : 'Simpan',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
