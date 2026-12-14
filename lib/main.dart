import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app/app.dart';
import 'core/database/app_database.dart';
import 'firebase_options.dart';
import 'features/01_auth/data/account_sqlite_ds.dart';
import 'features/01_auth/repository/account_repository.dart';
import 'features/04_reports/data/report_sqlite_ds.dart';
import 'features/04_reports/repository/report_repository.dart';
import 'features/04_reports/view/dashboard_summary_view.dart';
import 'features/04_reports/view/monthly_report_view.dart';
import 'features/04_reports/viewmodel/report_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on UnsupportedError {
    // Firebase belum dikonfigurasi untuk platform ini (misalnya Web).
  }
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }
  runApp(const FinanceApp());
}

/// Entry point sementara modul laporan hingga navigasi tim selesai digabung.
class KasKuReportsApp extends StatelessWidget {
  const KasKuReportsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E));
    return MaterialApp(
      title: 'KasKu',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: colors, useMaterial3: true),
      home: const _ReportsHome(),
    );
  }
}

class _ReportsHome extends StatefulWidget {
  const _ReportsHome();

  @override
  State<_ReportsHome> createState() => _ReportsHomeState();
}

class _ReportsHomeState extends State<_ReportsHome> {
  late final Future<int> _accountId;
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _accountId = AccountRepository(
      AccountSqliteDataSource(AppDatabase.instance),
    ).getActiveAccount().then((account) => account.id!);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _accountId,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text('Gagal membuka data lokal: ${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final accountId = snapshot.data!;
        return ChangeNotifierProvider(
          create: (_) => ReportViewModel(
            ReportRepository(ReportSqliteDataSource(AppDatabase.instance)),
          ),
          child: Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: _selected == 0
                    ? DashboardSummaryView(accountId: accountId)
                    : MonthlyReportView(accountId: accountId),
              ),
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selected,
              onDestinationSelected: (value) =>
                  setState(() => _selected = value),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.pie_chart_outline),
                  selectedIcon: Icon(Icons.pie_chart),
                  label: 'Ringkasan',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart),
                  label: 'Laporan',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
