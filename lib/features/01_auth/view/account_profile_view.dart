import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../data/account_model.dart';
import '../viewmodel/account_viewmodel.dart';

/// Halaman untuk melihat, mengubah, atau menambah akun/dompet lokal.
class AccountProfileView extends StatefulWidget {
  const AccountProfileView({super.key});

  @override
  State<AccountProfileView> createState() => _AccountProfileViewState();
}

class _AccountProfileViewState extends State<AccountProfileView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _balanceController = TextEditingController();
  int? _loadedAccountId;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  void _syncFormWithAccount(AccountModel? account) {
    if (account == null || account.id == _loadedAccountId) return;
    _loadedAccountId = account.id;
    _nameController.text = account.name;
    _emailController.text = account.email ?? '';
    _balanceController.text = account.initialBalance.toStringAsFixed(0);
  }

  Future<void> _saveProfile(AccountModel account) async {
    if (!_formKey.currentState!.validate()) return;

    final balance = CurrencyFormatter.tryParse(_balanceController.text) ?? -1;
    if (balance < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saldo awal tidak boleh negatif.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final vm = context.read<AccountViewModel>();
    final ok = await vm.updateAccount(
      account.copyWith(
        name: _nameController.text.trim(),
        email: _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
        clearEmail: _emailController.text.trim().isEmpty,
        initialBalance: balance,
      ),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Profil akun berhasil diperbarui.'
              : (vm.actionError ?? 'Gagal memperbarui akun.'),
        ),
      ),
    );
  }

  Future<void> _showCreateAccountDialog() async {
    final nameCtrl = TextEditingController();
    final balanceCtrl = TextEditingController(text: '0');

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Dompet / Akun'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Akun'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: balanceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Saldo Awal (Rp)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (created != true || !mounted) return;
    final vm = context.read<AccountViewModel>();
    final initialBalance = CurrencyFormatter.tryParse(balanceCtrl.text) ?? 0;
    final ok = await vm.createAccount(
      name: nameCtrl.text,
      initialBalance: initialBalance,
      setAsActive: true,
    );
    if (!mounted) return;
    if (!ok && vm.actionError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(vm.actionError!)));
    } else {
      _loadedAccountId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AccountViewModel>();
    final active = vm.activeAccount;
    _syncFormWithAccount(active);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil & Akun'),
        actions: [
          IconButton(
            onPressed: _showCreateAccountDialog,
            icon: const Icon(Icons.add),
            tooltip: 'Tambah Akun',
          ),
        ],
      ),
      body: LoadingOverlay(
        isLoading: _isSaving || vm.accountsState.isLoading,
        child: active == null
            ? const Center(child: Text('Akun belum tersedia.'))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Saldo Saat Ini'),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.format(vm.currentBalance),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Nama Akun',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty)
                              ? 'Nama akun wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email (Opsional)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _balanceController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Saldo Awal (Rp)',
                          ),
                          validator: (v) {
                            final parsed = CurrencyFormatter.tryParse(v ?? '');
                            if (parsed == null || parsed < 0) {
                              return 'Masukkan saldo awal >= 0';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => _saveProfile(active),
                            child: const Text('Simpan Perubahan'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (vm.accounts.length > 1) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Daftar Dompet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final item in vm.accounts)
                      ListTile(
                        leading: Icon(
                          item.isActive
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                        ),
                        title: Text(item.name),
                        subtitle: Text(
                          'Saldo awal: ${CurrencyFormatter.format(item.initialBalance)}',
                        ),
                        onTap: () async {
                          if (item.id == null) return;
                          await vm.switchActiveAccount(item.id!);
                          _loadedAccountId = null;
                        },
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (item.id == null) return;
                            final confirm = await showConfirmDialog(
                              context,
                              title: 'Hapus Akun',
                              message:
                                  'Hapus akun "${item.name}" beserta datanya?',
                            );
                            if (!confirm) return;
                            final ok = await vm.deleteAccount(item.id!);
                            if (!context.mounted) return;
                            if (!ok && vm.actionError != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(vm.actionError!)),
                              );
                            } else {
                              _loadedAccountId = null;
                            }
                          },
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }
}
