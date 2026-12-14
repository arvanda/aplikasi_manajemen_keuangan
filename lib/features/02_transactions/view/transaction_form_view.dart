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

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Transaksi' : 'Tambah Transaksi'),
      ),
      body: LoadingOverlay(
        isLoading: _isSaving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Pengeluaran'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Pemasukan'),
                    icon: Icon(Icons.arrow_downward),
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
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categories
                    .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _selectedCategoryId = value),
                validator: (v) => v == null ? 'Pilih kategori' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Judul Transaksi'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Judul transaksi wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nominal (Rp)'),
                validator: (v) {
                  final amount = CurrencyFormatter.tryParse(v ?? '');
                  if (amount == null || amount <= 0) {
                    return 'Nominal harus lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Theme.of(context).colorScheme.outline),
                ),
                leading: const Icon(Icons.calendar_today),
                title: const Text('Tanggal Transaksi'),
                subtitle: Text(DateFormatter.formatMedium(_selectedDate)),
                onTap: _pickDate,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Catatan (Opsional)',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submit,
                child: Text(_isEditing ? 'Simpan Perubahan' : 'Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
