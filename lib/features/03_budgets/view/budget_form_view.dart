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

    return List.generate(16, (index) => currentYear - 10 + index);
  }

  // Kategori sementara hanya untuk melihat tampilan dropdown.
  // ID negatif tidak boleh disimpan ke database.
  static final List<CategoryModel> _previewCategories = [
    CategoryModel(
      id: -1,
      name: 'Makanan & Minuman',
      type: TransactionType.expense,
      iconName: 'restaurant',
      colorHex: 0xFFE89B45,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -2,
      name: 'Transportasi',
      type: TransactionType.expense,
      iconName: 'directions_car',
      colorHex: 0xFF5596D1,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -3,
      name: 'Belanja',
      type: TransactionType.expense,
      iconName: 'shopping_bag',
      colorHex: 0xFFB77ACD,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -4,
      name: 'Tagihan & Utilitas',
      type: TransactionType.expense,
      iconName: 'receipt',
      colorHex: 0xFF6C9C91,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -5,
      name: 'Kesehatan',
      type: TransactionType.expense,
      iconName: 'medical_services',
      colorHex: 0xFFE47777,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -6,
      name: 'Pendidikan',
      type: TransactionType.expense,
      iconName: 'school',
      colorHex: 0xFF7186C8,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -7,
      name: 'Hiburan',
      type: TransactionType.expense,
      iconName: 'movie',
      colorHex: 0xFFCE8BBA,
      createdAt: DateTime(2026),
    ),
    CategoryModel(
      id: -8,
      name: 'Lainnya',
      type: TransactionType.expense,
      iconName: 'category',
      colorHex: 0xFF87949D,
      createdAt: DateTime(2026),
    ),
  ];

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
      if (mounted) {
        context.read<TransactionViewModel>().loadCategories();
      }
    });
  }

  @override
  void dispose() {
    _limitController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String get _monthKey => DateFormatter.toPeriod(_selectedMonth);

  List<CategoryModel> _getAvailableCategories(
    List<CategoryModel> realCategories,
  ) {
    if (realCategories.isNotEmpty) {
      return realCategories;
    }

    return _previewCategories;
  }

  bool get _isPreviewMode {
    return _selectedCategoryId != null && _selectedCategoryId! < 0;
  }

  void _changePeriod({int? month, int? year}) {
    setState(() {
      _selectedMonth = DateTime(
        year ?? _selectedMonth.year,
        month ?? _selectedMonth.month,
      );
    });
  }

  IconData _getCategoryIcon(String name) {
    switch (name) {
      case 'restaurant':
        return Icons.restaurant_outlined;
      case 'directions_car':
        return Icons.directions_car_outlined;
      case 'shopping_bag':
        return Icons.shopping_bag_outlined;
      case 'receipt':
        return Icons.receipt_long_outlined;
      case 'medical_services':
        return Icons.medical_services_outlined;
      case 'school':
        return Icons.school_outlined;
      case 'movie':
        return Icons.movie_outlined;
      default:
        return Icons.category_outlined;
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null) return;

    // Kategori contoh hanya boleh digunakan untuk pratinjau.
    if (_isPreviewMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kategori contoh hanya untuk melihat tampilan. '
            'Penyimpanan menunggu database kategori aktif.',
          ),
        ),
      );
      return;
    }

    final accountId = context.read<AccountViewModel>().activeAccount?.id;

    if (accountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Akun aktif belum tersedia.')),
      );
      return;
    }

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

  Widget _buildPeriodSelector(ThemeData theme, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pilih Bulan dan Tahun',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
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
                    DropdownButtonFormField<int>(
                      initialValue: _selectedMonth.month,
                      isExpanded: true,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: List.generate(
                        _monthNames.length,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text(_monthNames[index]),
                        ),
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          _changePeriod(month: value);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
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
                    DropdownButtonFormField<int>(
                      initialValue:
                          _availableYears.contains(_selectedMonth.year)
                          ? _selectedMonth.year
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      hint: const Text('Tahun'),
                      items: _availableYears.map((year) {
                        return DropdownMenuItem(
                          value: year,
                          child: Text('$year'),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          _changePeriod(year: value);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Periode: $_monthKey',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final realCategories = context
        .watch<TransactionViewModel>()
        .categoriesByType(TransactionType.expense);

    final categories = _getAvailableCategories(realCategories);

    final selectedCategoryExists = categories.any(
      (category) => category.id == _selectedCategoryId,
    );

    final effectiveCategoryId = selectedCategoryExists
        ? _selectedCategoryId
        : categories.firstOrNull?.id;

    final isPreview = realCategories.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Anggaran' : 'Tambah Anggaran'),
        centerTitle: false,
      ),
      body: LoadingOverlay(
        isLoading: _isSaving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _isEditing ? 'Perbarui Anggaran' : 'Atur Anggaranmu',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tentukan batas pengeluaran agar keuanganmu '
                'lebih terencana.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 24),

              _sectionTitle('Periode Anggaran'),
              const SizedBox(height: 10),
              _buildPeriodSelector(theme, colorScheme),

              const SizedBox(height: 24),

              _sectionTitle('Kategori Pengeluaran'),
              const SizedBox(height: 10),

              DropdownButtonFormField<int>(
                key: ValueKey(effectiveCategoryId),
                initialValue: effectiveCategoryId,
                isExpanded: true,
                decoration: InputDecoration(
                  hintText: 'Pilih kategori',
                  prefixIcon: const Icon(Icons.category_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                items: categories.map((category) {
                  final categoryColor = Color(category.colorHex);

                  return DropdownMenuItem<int>(
                    value: category.id,
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _getCategoryIcon(category.iconName),
                            color: categoryColor,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            category.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedCategoryId = value;
                  });
                },
                validator: (_) {
                  final isCategorySelected = categories.any(
                    (category) => category.id == _selectedCategoryId,
                  );

                  if (!isCategorySelected) {
                    return 'Pilih kategori pengeluaran';
                  }

                  return null;
                },
              ),

              if (isPreview) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: colorScheme.tertiary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Kategori contoh untuk pratinjau tampilan. '
                        'Belum terhubung dengan database.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.tertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 24),

              _sectionTitle('Batas Anggaran'),
              const SizedBox(height: 10),

              TextFormField(
                controller: _limitController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.payments_outlined),
                  prefixText: 'Rp ',
                  hintText: 'Contoh: 500000',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                validator: (value) {
                  final parsed = CurrencyFormatter.tryParse(value ?? '');

                  if (parsed == null || parsed <= 0) {
                    return 'Masukkan batas anggaran lebih dari 0';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 24),

              _sectionTitle('Catatan'),
              const SizedBox(height: 10),

              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Tambahkan catatan jika diperlukan...',
                  alignLabelWithHint: true,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 42),
                    child: Icon(Icons.notes_outlined),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _submit,
                  icon: Icon(_isEditing ? Icons.save_outlined : Icons.add),
                  label: Text(
                    _isEditing ? 'Simpan Perubahan' : 'Simpan Anggaran',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}
