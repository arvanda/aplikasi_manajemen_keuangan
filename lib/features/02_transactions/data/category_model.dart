import '../../../core/constants/db_constants.dart';
import '../../../core/error/app_exception.dart';

/// Transaction classification stored in SQLite (`income` or `expense`).
enum TransactionType {
  income('income'),
  expense('expense');

  const TransactionType(this.value);
  final String value;

  static TransactionType fromString(String raw) {
    return switch (raw) {
      'income' => TransactionType.income,
      'expense' => TransactionType.expense,
      _ => throw ValidationException('Tipe transaksi tidak valid: $raw'),
    };
  }
}

/// Represents a transaction category (default or user-defined).
class CategoryModel {
  final int? id;
  final String name;
  final TransactionType type;
  final String iconName;
  final int colorHex;
  final bool isDefault;
  final DateTime createdAt;

  const CategoryModel({
    this.id,
    required this.name,
    required this.type,
    this.iconName = 'category',
    this.colorHex = 0xFF607D8B,
    this.isDefault = false,
    required this.createdAt,
  });

  factory CategoryModel.fromMap(Map<String, Object?> map) {
    return CategoryModel(
      id: map[DbConstants.colId] as int?,
      name: map[DbConstants.colCategoryName] as String,
      type: TransactionType.fromString(
        map[DbConstants.colCategoryType] as String,
      ),
      iconName:
          (map[DbConstants.colCategoryIconName] as String?) ?? 'category',
      colorHex:
          (map[DbConstants.colCategoryColorHex] as int?) ?? 0xFF607D8B,
      isDefault: (map[DbConstants.colCategoryIsDefault] as int? ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map[DbConstants.colCreatedAt] as int,
      ),
    );
  }

  Map<String, Object?> toMap({bool includeId = false}) {
    final map = <String, Object?>{
      DbConstants.colCategoryName: name,
      DbConstants.colCategoryType: type.value,
      DbConstants.colCategoryIconName: iconName,
      DbConstants.colCategoryColorHex: colorHex,
      DbConstants.colCategoryIsDefault: isDefault ? 1 : 0,
      DbConstants.colCreatedAt: createdAt.millisecondsSinceEpoch,
    };
    if (includeId && id != null) {
      map[DbConstants.colId] = id;
    }
    return map;
  }

  CategoryModel copyWith({
    int? id,
    String? name,
    TransactionType? type,
    String? iconName,
    int? colorHex,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
