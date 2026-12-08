import 'package:flutter/material.dart';
import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app/app.dart';
import 'core/constants/db_constants.dart';
import 'core/database/app_database.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(const FinanceApp());
}
