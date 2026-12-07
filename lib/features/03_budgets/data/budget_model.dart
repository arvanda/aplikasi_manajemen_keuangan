import '../../../core/constants/db_constants.dart';

/// Model batas anggaran bulanan (`month_key` format `YYYY-MM`) per kategori.
class BudgetModel {
  final int? id;
  final int accountId;
  final int categoryId;
  final double amountLimit;
  final String monthKey;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BudgetModel({
    this.id,
    required this.accountId,
    required this.categoryId,
    required this.amountLimit,
    required this.monthKey,
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BudgetModel.fromMap(Map<String, Object?> map) {
    return BudgetModel(
      id: map[DbConstants.colId] as int?,
      accountId: map[DbConstants.colAccountId] as int,
      categoryId: map[DbConstants.colCategoryId] as int,
      amountLimit: (map[DbConstants.colBudgetAmountLimit] as num).toDouble(),
      monthKey: map[DbConstants.colBudgetMonthKey] as String,
      note: map[DbConstants.colBudgetNote] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map[DbConstants.colCreatedAt] as int,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        map[DbConstants.colUpdatedAt] as int,
      ),
    );
  }

  Map<String, Object?> toMap() {
    return {
      DbConstants.colAccountId: accountId,
      DbConstants.colCategoryId: categoryId,
      DbConstants.colBudgetAmountLimit: amountLimit,
      DbConstants.colBudgetMonthKey: monthKey,
      DbConstants.colBudgetNote: note,
      DbConstants.colCreatedAt: createdAt.millisecondsSinceEpoch,
      DbConstants.colUpdatedAt: updatedAt.millisecondsSinceEpoch,
    };
  }

  BudgetModel copyWith({
    int? id,
    int? accountId,
    int? categoryId,
    double? amountLimit,
    String? monthKey,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
      amountLimit: amountLimit ?? this.amountLimit,
      monthKey: monthKey ?? this.monthKey,
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Gabungan anggaran dengan info kategori serta total pengeluaran bulan berjalan.
class BudgetProgressModel {
  final BudgetModel budget;
  final String categoryName;
  final String categoryIconName;
  final int categoryColorHex;
  final double spentAmount;

  const BudgetProgressModel({
    required this.budget,
    required this.categoryName,
    required this.categoryIconName,
    required this.categoryColorHex,
    required this.spentAmount,
  });

  double get remainingAmount => budget.amountLimit - spentAmount;

  double get usageRatio =>
      budget.amountLimit <= 0 ? 0.0 : spentAmount / budget.amountLimit;

  bool get isExceeded => spentAmount > budget.amountLimit;

  bool get isNearLimit => !isExceeded && usageRatio >= 0.8;
}
