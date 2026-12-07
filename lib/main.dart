import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/constants/db_constants.dart';
import 'core/database/app_database.dart';

/// Memastikan koneksi SQLite terbuka, foreign key aktif, dan tabel seed tersedia.
Future<String> verifyDatabaseConnection(AppDatabase appDb) async {
  final db = await appDb.database;
  final fkRows = await db.rawQuery('PRAGMA foreign_keys');
  final fkEnabled = fkRows.first['foreign_keys'] == 1;
  final accounts = await db.rawQuery(
    'SELECT COUNT(*) AS total FROM ${DbConstants.tableAccounts}',
  );
  final categories = await db.rawQuery(
    'SELECT COUNT(*) AS total FROM ${DbConstants.tableCategories}',
  );
  final totalAccounts = accounts.first['total'];
  final totalCategories = categories.first['total'];

  return 'SQLite terhubung (open=${db.isOpen}, foreign_keys=$fkEnabled, '
      'akun=$totalAccounts, kategori=$totalCategories)';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final status = await verifyDatabaseConnection(AppDatabase.instance);
    debugPrint(status);
  } catch (e) {
    debugPrint('Gagal terhubung ke SQLite: $e');
  }
  runApp(const FinanceApp());
}
