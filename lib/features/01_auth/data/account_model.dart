import '../../../core/constants/db_constants.dart';

/// Model akun/dompet lokal pengguna.
class AccountModel {
  final int? id;
  final String name;
  final String? email;
  final double initialBalance;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AccountModel({
    this.id,
    required this.name,
    this.email,
    this.initialBalance = 0.0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory AccountModel.fromMap(Map<String, Object?> map) {
    return AccountModel(
      id: map[DbConstants.colId] as int?,
      name: map[DbConstants.colAccountName] as String,
      email: map[DbConstants.colAccountEmail] as String?,
      initialBalance:
          (map[DbConstants.colAccountInitialBalance] as num?)?.toDouble() ??
          0.0,
      isActive: (map[DbConstants.colAccountIsActive] as int? ?? 0) == 1,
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
      DbConstants.colAccountName: name,
      DbConstants.colAccountEmail: email,
      DbConstants.colAccountInitialBalance: initialBalance,
      DbConstants.colAccountIsActive: isActive ? 1 : 0,
      DbConstants.colCreatedAt: createdAt.millisecondsSinceEpoch,
      DbConstants.colUpdatedAt: updatedAt.millisecondsSinceEpoch,
    };
  }

  AccountModel copyWith({
    int? id,
    String? name,
    String? email,
    bool clearEmail = false,
    double? initialBalance,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AccountModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: clearEmail ? null : (email ?? this.email),
      initialBalance: initialBalance ?? this.initialBalance,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
