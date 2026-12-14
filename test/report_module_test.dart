import 'package:aplikasi_manajemen_keuangan/core/database/app_database.dart';
import 'package:aplikasi_manajemen_keuangan/features/01_auth/data/account_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/01_auth/repository/account_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/data/category_model.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/data/transaction_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/02_transactions/repository/transaction_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/data/report_sqlite_ds.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/repository/report_repository.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/view/monthly_report_view.dart';
import 'package:aplikasi_manajemen_keuangan/features/04_reports/viewmodel/report_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late AppDatabase db;
  late TransactionRepository transactions;
  late ReportRepository reports;
  late int accountId;

  setUp(() async {
    db = AppDatabase.forTesting(databaseFactoryFfi);
    transactions = TransactionRepository(TransactionSqliteDataSource(db));
    reports = ReportRepository(ReportSqliteDataSource(db));
    accountId = (await AccountRepository(
      AccountSqliteDataSource(db),
    ).getActiveAccount()).id!;
  });

  tearDown(() => db.close());

  test(
    'laporan dan pencarian dibatasi bulan dan karakter khusus literal',
    () async {
      final category = (await transactions.getCategories(
        type: TransactionType.expense,
      )).first;
      for (final entry in [
        (title: 'Diskon 50%', date: DateTime(2026, 12, 2), amount: 50.0),
        (title: 'Makan siang', date: DateTime(2026, 12, 3), amount: 30.0),
        (title: 'Diskon 50%', date: DateTime(2027, 1, 1), amount: 90.0),
      ]) {
        await transactions.createTransaction(
          accountId: accountId,
          categoryId: category.id!,
          type: TransactionType.expense,
          amount: entry.amount,
          title: entry.title,
          transactionDate: entry.date,
        );
      }
      final december = await reports.getMonthlyReport(
        accountId: accountId,
        monthKey: '2026-12',
      );
      expect(december.totalExpense, 80);
      expect(december.netCashflow, -80);
      expect(december.summary.monthlyTransactionCount, 2);
      final matches = await reports.searchTransactions(
        accountId: accountId,
        period: '2026-12',
        searchQuery: '%',
      );
      expect(matches.map((tx) => tx.title), ['Diskon 50%']);
      final empty = await reports.getMonthlyReport(
        accountId: accountId,
        monthKey: '2026-11',
      );
      expect(empty.totalExpense, 0);
      expect(empty.summary.monthlyTransactionCount, 0);
    },
  );

  testWidgets('layar laporan menampilkan keadaan kosong dan ganti bulan', (
    tester,
  ) async {
    final vm = ReportViewModel(reports);
      await tester.runAsync(
        () => vm.loadReport(accountId: accountId, period: '2026-12'),
      );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(home: MonthlyReportView(accountId: accountId)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Desember 2026'), findsOneWidget);
    expect(find.text('Belum ada transaksi pada periode ini.'), findsOneWidget);
    await tester.tap(find.byTooltip('Bulan sebelumnya'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
  });
}
