import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/constants/app_constants.dart';
import '../viewmodel/account_viewmodel.dart';

/// Halaman pengaturan tema aplikasi dan akses ke profil akun.
class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final accountVm = context.watch<AccountViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: const Text('Profil & Akun'),
            subtitle: Text(
              accountVm.activeAccount?.name ?? AppConstants.defaultAccountName,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.accountProfile),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Tema Tampilan',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          RadioGroup<ThemeMode>(
            groupValue: accountVm.themeMode,
            onChanged: (mode) {
              if (mode != null) accountVm.setThemeMode(mode);
            },
            child: const Column(
              children: [
                RadioListTile<ThemeMode>(
                  title: Text('Ikuti Sistem'),
                  value: ThemeMode.system,
                ),
                RadioListTile<ThemeMode>(
                  title: Text('Mode Terang'),
                  value: ThemeMode.light,
                ),
                RadioListTile<ThemeMode>(
                  title: Text('Mode Gelap'),
                  value: ThemeMode.dark,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
