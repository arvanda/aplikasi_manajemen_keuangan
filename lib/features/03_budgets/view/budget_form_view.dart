import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../../01_auth/viewmodel/account_viewmodel.dart';
import '../../02_transactions/data/category_model.dart';
import '../../02_transactions/viewmodel/transaction_viewmodel.dart';
import '../data/budget_model.dart';
import '../viewmodel/budget_viewmodel.dart';

/// Form tambah atau ubah batas anggaran bulanan (`YYYY-MM`).
class BudgetFormView extends StatefulWidget {
  final BudgetProgressModel? existingBudget;

  const BudgetFormView({super.key, this.existingBudget});

  @override
  State<BudgetFormView> createState() => _BudgetFormViewState();
}

class _BudgetFormViewState extends State<BudgetFormView> {
  final _formKey = GlobalKey<FormState>();
  final _limitController = TextEditingController();
  final _noteController = TextEditingController();

  int? _selectedCategoryId;
  late DateTime _selectedMonth;
  bool _isSaving = false;

  bool get _isEditing => widget.existingBudget != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBudget?.budget;
    if (existing != null) {
      _selectedCategoryId = existing.categoryId;
      _limitController.text = existing.amountLimit.toStringAsFixed(0);
      _noteController.text = existing.note ?? '';
      _selectedMonth = DateFormatter.startOfPeriod(existing.monthKey);
    } else {
      _selectedMonth = DateTime.now();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TransactionViewModel>().loadCategories();
    });
  }

  @override
  void dispose() {
    _limitController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String get _monthKey => DateFormatter.toPeriod(_selectedMonth);

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final accountId = context.read<AccountViewModel>().activeAccount?.id;
    if (accountId == null || _selectedCategoryId == null) return;

    final limit = CurrencyFormatter.tryParse(_limitController.text) ?? 0;
    if (limit <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Batas anggaran harus lebih dari 0.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final budgetVm = context.read<BudgetViewModel>();
    final ok = await budgetVm.saveBudget(
      id: widget.existingBudget?.budget.id,
      accountId: accountId,
      categoryId: _selectedCategoryId!,
      amountLimit: limit,
      monthKey: _monthKey,
      note: _noteController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(budgetVm.actionError ?? 'Gagal menyimpan anggaran.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<TransactionViewModel>().categoriesByType(
      TransactionType.expense,
    );
    if (categories.isNotEmpty &&
        !categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = categories.first.id;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Anggaran' : 'Tambah Anggaran'),
      ),
      body: LoadingOverlay(
        isLoading: _isSaving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => _changeMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text(
                        '${DateFormatter.formatPeriodLabel(_monthKey)} ($_monthKey)',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      IconButton(
                        onPressed: () => _changeMonth(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(
                  labelText: 'Kategori Pengeluaran',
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _limitController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Batas Anggaran (Rp)',
                ),
                validator: (v) {
                  final parsed = CurrencyFormatter.tryParse(v ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Batas anggaran harus lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan (Opsional)',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submit,
                child: Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Anggaran'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
