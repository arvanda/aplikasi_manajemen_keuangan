import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import '../constants/db_constants.dart';
import '../error/app_exception.dart';

/// Pengelola database SQLite lokal untuk akun, kategori, transaksi, dan anggaran.
class AppDatabase {
  AppDatabase._internal([this._customFactory, this._customPath]);

  /// Singleton untuk dipakai aplikasi saat runtime.
  static final AppDatabase instance = AppDatabase._internal();

  /// Instance terisolasi (misal `sqflite_common_ffi` in-memory) untuk unit test.
  factory AppDatabase.forTesting(
    DatabaseFactory factory, {
    String path = inMemoryDatabasePath,
  }) {
    return AppDatabase._internal(factory, path);
  }

  final DatabaseFactory? _customFactory;
  final String? _customPath;

  Database? _database;
  Future<Database>? _openingFuture;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _openingFuture ??= _openDatabase();
    try {
      _database = await _openingFuture;
      return _database!;
    } finally {
      _openingFuture = null;
    }
  }

  Future<Database> _openDatabase() async {
    try {
      final factory = _customFactory ?? databaseFactory;
      final dbPath =
          _customPath ??
          p.join(await factory.getDatabasesPath(), DbConstants.databaseName);

      return await factory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: DbConstants.databaseVersion,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
        ),
      );
    } catch (e) {
      throw AppDatabaseException(
        'Gagal membuka database lokal SQLite.',
        cause: e,
      );
    }
  }

  Future<void> _onConfigure(Database db) async {
    // Wajib diaktifkan per koneksi agar constraint FOREIGN KEY berjalan di SQLite.
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${DbConstants.tableAccounts} (
        ${DbConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colAccountName} TEXT NOT NULL,
        ${DbConstants.colAccountEmail} TEXT,
        ${DbConstants.colAccountInitialBalance} REAL NOT NULL DEFAULT 0 CHECK (${DbConstants.colAccountInitialBalance} >= 0),
        ${DbConstants.colAccountIsActive} INTEGER NOT NULL DEFAULT 1,
        ${DbConstants.colCreatedAt} INTEGER NOT NULL,
        ${DbConstants.colUpdatedAt} INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbConstants.tableCategories} (
        ${DbConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colCategoryName} TEXT NOT NULL,
        ${DbConstants.colCategoryType} TEXT NOT NULL CHECK (${DbConstants.colCategoryType} IN ('income', 'expense')),
        ${DbConstants.colCategoryIconName} TEXT NOT NULL DEFAULT 'category',
        ${DbConstants.colCategoryColorHex} INTEGER NOT NULL DEFAULT ${0xFF607D8B},
        ${DbConstants.colCategoryIsDefault} INTEGER NOT NULL DEFAULT 0,
        ${DbConstants.colCreatedAt} INTEGER NOT NULL,
        UNIQUE(${DbConstants.colCategoryName}, ${DbConstants.colCategoryType})
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbConstants.tableTransactions} (
        ${DbConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colAccountId} INTEGER NOT NULL,
        ${DbConstants.colCategoryId} INTEGER NOT NULL,
        ${DbConstants.colTransactionType} TEXT NOT NULL CHECK (${DbConstants.colTransactionType} IN ('income', 'expense')),
        ${DbConstants.colTransactionAmount} REAL NOT NULL CHECK (${DbConstants.colTransactionAmount} > 0),
        ${DbConstants.colTransactionTitle} TEXT NOT NULL,
        ${DbConstants.colTransactionNote} TEXT,
        ${DbConstants.colTransactionDate} INTEGER NOT NULL,
        ${DbConstants.colCreatedAt} INTEGER NOT NULL,
        ${DbConstants.colUpdatedAt} INTEGER NOT NULL,
        FOREIGN KEY (${DbConstants.colAccountId})
          REFERENCES ${DbConstants.tableAccounts}(${DbConstants.colId})
          ON DELETE CASCADE,
        FOREIGN KEY (${DbConstants.colCategoryId})
          REFERENCES ${DbConstants.tableCategories}(${DbConstants.colId})
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE ${DbConstants.tableBudgets} (
        ${DbConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DbConstants.colAccountId} INTEGER NOT NULL,
        ${DbConstants.colCategoryId} INTEGER NOT NULL,
        ${DbConstants.colBudgetAmountLimit} REAL NOT NULL CHECK (${DbConstants.colBudgetAmountLimit} > 0),
        ${DbConstants.colBudgetPeriod} TEXT NOT NULL CHECK (length(${DbConstants.colBudgetPeriod}) = 7 AND ${DbConstants.colBudgetPeriod} LIKE '____-__'),
        ${DbConstants.colBudgetNote} TEXT,
        ${DbConstants.colCreatedAt} INTEGER NOT NULL,
        ${DbConstants.colUpdatedAt} INTEGER NOT NULL,
        FOREIGN KEY (${DbConstants.colAccountId})
          REFERENCES ${DbConstants.tableAccounts}(${DbConstants.colId})
          ON DELETE CASCADE,
        FOREIGN KEY (${DbConstants.colCategoryId})
          REFERENCES ${DbConstants.tableCategories}(${DbConstants.colId})
          ON DELETE CASCADE,
        UNIQUE(${DbConstants.colAccountId}, ${DbConstants.colCategoryId}, ${DbConstants.colBudgetPeriod})
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_transactions_account_date
      ON ${DbConstants.tableTransactions} (${DbConstants.colAccountId}, ${DbConstants.colTransactionDate} DESC)
    ''');
    await db.execute('''
      CREATE INDEX idx_budgets_account_period
      ON ${DbConstants.tableBudgets} (${DbConstants.colAccountId}, ${DbConstants.colBudgetPeriod})
    ''');

    await _seedInitialData(db);
  }

  Future<void> _seedInitialData(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();

    batch.insert(DbConstants.tableAccounts, {
      DbConstants.colAccountName: AppConstants.defaultAccountName,
      DbConstants.colAccountInitialBalance: 0.0,
      DbConstants.colAccountIsActive: 1,
      DbConstants.colCreatedAt: now,
      DbConstants.colUpdatedAt: now,
    });

    for (final category in _defaultCategories) {
      batch.insert(DbConstants.tableCategories, {
        ...category,
        DbConstants.colCategoryIsDefault: 1,
        DbConstants.colCreatedAt: now,
      });
    }

    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  static const List<Map<String, Object>> _defaultCategories = [
    // Kategori pengeluaran
    {
      DbConstants.colCategoryName: 'Makanan & Minuman',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'restaurant',
      DbConstants.colCategoryColorHex: 0xFFE57373,
    },
    {
      DbConstants.colCategoryName: 'Transportasi',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'directions_car',
      DbConstants.colCategoryColorHex: 0xFF64B5F6,
    },
    {
      DbConstants.colCategoryName: 'Belanja',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'shopping_bag',
      DbConstants.colCategoryColorHex: 0xFFBA68C8,
    },
    {
      DbConstants.colCategoryName: 'Tagihan & Utilitas',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'receipt_long',
      DbConstants.colCategoryColorHex: 0xFFFFB74D,
    },
    {
      DbConstants.colCategoryName: 'Kesehatan',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'local_hospital',
      DbConstants.colCategoryColorHex: 0xFF4DB6AC,
    },
    {
      DbConstants.colCategoryName: 'Pendidikan',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'school',
      DbConstants.colCategoryColorHex: 0xFF7986CB,
    },
    {
      DbConstants.colCategoryName: 'Hiburan',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'movie',
      DbConstants.colCategoryColorHex: 0xFFF06292,
    },
    {
      DbConstants.colCategoryName: 'Lainnya',
      DbConstants.colCategoryType: 'expense',
      DbConstants.colCategoryIconName: 'more_horiz',
      DbConstants.colCategoryColorHex: 0xFF90A4AE,
    },
    // Kategori pemasukan
    {
      DbConstants.colCategoryName: 'Gaji',
      DbConstants.colCategoryType: 'income',
      DbConstants.colCategoryIconName: 'payments',
      DbConstants.colCategoryColorHex: 0xFF66BB6A,
    },
    {
      DbConstants.colCategoryName: 'Bonus',
      DbConstants.colCategoryType: 'income',
      DbConstants.colCategoryIconName: 'card_giftcard',
      DbConstants.colCategoryColorHex: 0xFF26A69A,
    },
    {
      DbConstants.colCategoryName: 'Investasi',
      DbConstants.colCategoryType: 'income',
      DbConstants.colCategoryIconName: 'trending_up',
      DbConstants.colCategoryColorHex: 0xFF42A5F5,
    },
    {
      DbConstants.colCategoryName: 'Usaha',
      DbConstants.colCategoryType: 'income',
      DbConstants.colCategoryIconName: 'storefront',
      DbConstants.colCategoryColorHex: 0xFF9CCC65,
    },
    {
      DbConstants.colCategoryName: 'Hadiah',
      DbConstants.colCategoryType: 'income',
      DbConstants.colCategoryIconName: 'redeem',
      DbConstants.colCategoryColorHex: 0xFFFFCA28,
    },
    {
      DbConstants.colCategoryName: 'Lainnya',
      DbConstants.colCategoryType: 'income',
      DbConstants.colCategoryIconName: 'more_horiz',
      DbConstants.colCategoryColorHex: 0xFF78909C,
    },
  ];
}
