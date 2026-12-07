import 'package:aplikasi_manajemen_keuangan/app/app.dart';
import 'package:aplikasi_manajemen_keuangan/core/database/app_database.dart';
import 'package:aplikasi_manajemen_keuangan/core/preferences/theme_preferences.dart';
import 'package:aplikasi_manajemen_keuangan/main.dart' as app_main;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('FinanceApp dan verifyDatabaseConnection berjalan normal', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final sharedPrefs = await SharedPreferences.getInstance();
    final testDb = AppDatabase.forTesting(databaseFactoryFfi);

    final status = await app_main.verifyDatabaseConnection(testDb);
    expect(status, contains('open=true'));
    expect(status, contains('foreign_keys=true'));
    expect(status, contains('akun=1'));
    expect(status, contains('kategori=14'));

    await tester.pumpWidget(
      FinanceApp(
        database: testDb,
        preferences: ThemePreferences(sharedPreferences: sharedPrefs),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dasbor'), findsWidgets);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('Anggaran'), findsOneWidget);
    expect(find.text('Laporan'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada transaksi'), findsOneWidget);

    await testDb.close();
  });
}
