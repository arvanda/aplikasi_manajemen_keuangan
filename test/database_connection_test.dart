import 'package:aplikasi_manajemen_keuangan/core/constants/db_constants.dart';
import 'package:aplikasi_manajemen_keuangan/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDb;

  setUp(() {
    appDb = AppDatabase.forTesting(databaseFactoryFfi);
  });

  tearDown(() async {
    await appDb.close();
  });

  test('Database terbuka dan PRAGMA foreign_keys aktif', () async {
    final db = await appDb.database;

    expect(db.isOpen, isTrue);

    final hasilPragma = await db.rawQuery('PRAGMA foreign_keys');
    expect(hasilPragma.first['foreign_keys'], 1);
  });

  test('Tabel categories dan transactions bisa insert serta query', () async {
    final db = await appDb.database;
    final waktuSekarang = DateTime.now().millisecondsSinceEpoch;

    final idKategori = await db.insert(DbConstants.tableCategories, {
      DbConstants.colCategoryName: 'Jajan Uji',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCreatedAt: waktuSekarang,
    });

    final idTransaksi = await db.insert(DbConstants.tableTransactions, {
      DbConstants.colAccountId: 1,
      DbConstants.colCategoryId: idKategori,
      DbConstants.colTransactionType: 'expense',
      DbConstants.colTransactionAmount: 25000.0,
      DbConstants.colTransactionTitle: 'Beli Es Teh',
      DbConstants.colTransactionDate: waktuSekarang,
      DbConstants.colCreatedAt: waktuSekarang,
      DbConstants.colUpdatedAt: waktuSekarang,
    });

    final daftarTransaksi = await db.query(
      DbConstants.tableTransactions,
      where: '${DbConstants.colId} = ?',
      whereArgs: [idTransaksi],
    );

    expect(daftarTransaksi, hasLength(1));
    expect(daftarTransaksi.first[DbConstants.colTransactionTitle], 'Beli Es Teh');
    expect(daftarTransaksi.first[DbConstants.colTransactionAmount], 25000.0);
  });

  test('Foreign key menolak hapus kategori yang dipakai transaksi', () async {
    final db = await appDb.database;
    final waktuSekarang = DateTime.now().millisecondsSinceEpoch;

    final daftarKategori = await db.query(
      DbConstants.tableCategories,
      where: '${DbConstants.colCategoryType} = ?',
      whereArgs: ['expense'],
      limit: 1,
    );
    final idKategori = daftarKategori.first[DbConstants.colId] as int;

    await db.insert(DbConstants.tableTransactions, {
      DbConstants.colAccountId: 1,
      DbConstants.colCategoryId: idKategori,
      DbConstants.colTransactionType: 'expense',
      DbConstants.colTransactionAmount: 15000.0,
      DbConstants.colTransactionTitle: 'Parkir',
      DbConstants.colTransactionDate: waktuSekarang,
      DbConstants.colCreatedAt: waktuSekarang,
      DbConstants.colUpdatedAt: waktuSekarang,
    });

    await expectLater(
      db.delete(
        DbConstants.tableCategories,
        where: '${DbConstants.colId} = ?',
        whereArgs: [idKategori],
      ),
      throwsA(isA<DatabaseException>()),
    );
  });
}
