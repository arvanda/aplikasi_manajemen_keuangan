import '../../../core/constants/db_constants.dart';
import 'category_model.dart';

/// Represents a single income or expense transaction in SQLite.
class TransactionModel {
  final int? id;
  final int accountId;
  final int categoryId;
  final TransactionType type;
  final double amount;
  final String title;
  final String? note;
  final DateTime transactionDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Optional denormalized fields populated via SQL JOIN on categories.
  final String? categoryName;
  final String? categoryIconName;
  final int? categoryColorHex;

  const TransactionModel({
    this.id,
    required this.accountId,
    required this.categoryId,
    required this.type,
    required this.amount,
    required this.title,
    this.note,
    required this.transactionDate,
    required this.createdAt,
    required this.updatedAt,
    this.categoryName,
    this.categoryIconName,
    this.categoryColorHex,
  });

  factory TransactionModel.fromMap(Map<String, Object?> map) {
    return TransactionModel(
      id: map[DbConstants.colId] as int?,
      accountId: map[DbConstants.colAccountId] as int,
      categoryId: map[DbConstants.colCategoryId] as int,
      type: TransactionType.fromString(
        map[DbConstants.colTransactionType] as String,
      ),
      amount: (map[DbConstants.colTransactionAmount] as num).toDouble(),
      title: map[DbConstants.colTransactionTitle] as String,
      note: map[DbConstants.colTransactionNote] as String?,
      transactionDate: DateTime.fromMillisecondsSinceEpoch(
        map[DbConstants.colTransactionDate] as int,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map[DbConstants.colCreatedAt] as int,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        map[DbConstants.colUpdatedAt] as int,
      ),
      categoryName: map['category_name'] as String?,
      categoryIconName: map['category_icon_name'] as String?,
      categoryColorHex: map['category_color_hex'] as int?,
    );
  }

  Map<String, Object?> toMap({bool includeId = false}) {
    final map = <String, Object?>{
      DbConstants.colAccountId: accountId,
      DbConstants.colCategoryId: categoryId,
      DbConstants.colTransactionType: type.value,
      DbConstants.colTransactionAmount: amount,
      DbConstants.colTransactionTitle: title,
      DbConstants.colTransactionNote: note,
      DbConstants.colTransactionDate: transactionDate.millisecondsSinceEpoch,
      DbConstants.colCreatedAt: createdAt.millisecondsSinceEpoch,
      DbConstants.colUpdatedAt: updatedAt.millisecondsSinceEpoch,
    };
    if (includeId && id != null) {
      map[DbConstants.colId] = id;
    }
    return map;
  }

  TransactionModel copyWith({
    int? id,
    int? accountId,
    int? categoryId,
    TransactionType? type,
    double? amount,
    String? title,
    String? note,
    bool clearNote = false,
    DateTime? transactionDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? categoryName,
    String? categoryIconName,
    int? categoryColorHex,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      title: title ?? this.title,
      note: clearNote ? null : (note ?? this.note),
      transactionDate: transactionDate ?? this.transactionDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      categoryName: categoryName ?? this.categoryName,
      categoryIconName: categoryIconName ?? this.categoryIconName,
      categoryColorHex: categoryColorHex ?? this.categoryColorHex,
    );
  }
}
