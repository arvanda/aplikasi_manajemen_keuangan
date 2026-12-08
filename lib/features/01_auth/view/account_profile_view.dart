import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/routes.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../data/account_model.dart';
import '../viewmodel/account_viewmodel.dart';

/// Halaman untuk melihat, mengubah, menambah dompet lokal, atau menghapus akun permanen.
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
              ? 'Profil dompet berhasil diperbarui.'
              : (vm.actionError ?? 'Gagal memperbarui dompet.'),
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
        title: const Text('Tambah Dompet Baru'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Dompet (mis. Tabungan / Cash)'),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vm.actionError!)),
      );
    } else {
      _loadedAccountId = null;
    }
  }

  /// Hapus akun secara permanen dari Firebase Authentication sekaligus membersihkan data lokal.
  Future<void> _handleDeletePermanentAccount(AccountViewModel vm) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final passwordCtrl = TextEditingController();
    bool obscure = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Hapus Akun Permanen?',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tindakan ini akan menghapus akun Firebase serta seluruh data dompet & transaksi lokal secara permanen. Email ini nantinya dapat didaftarkan kembali dari awal.',
                style: TextStyle(fontSize: 13),
              ),
              if (firebaseUser != null && firebaseUser.email != null) ...[
                const SizedBox(height: 14),
                Text(
                  'Konfirmasi kata sandi untuk ${firebaseUser.email}:',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: passwordCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setDialogState(() => obscure = !obscure),
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Hapus Permanen'),
            ),
          ],
        ),
      ),
    );

    final enteredPassword = passwordCtrl.text.trim();
    

    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);

    try {
      // 1. Jika login via Firebase Auth, re-autentikasi lalu hapus akun dari server Firebase
      if (firebaseUser != null) {
        final email = firebaseUser.email;
        if (email != null) {
          if (enteredPassword.isEmpty) {
            setState(() => _isSaving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Masukkan kata sandi untuk menghapus akun.')),
            );
            return;
          }
          final credential = EmailAuthProvider.credential(
            email: email,
            password: enteredPassword,
          );
          await firebaseUser.reauthenticateWithCredential(credential);
        }
        await firebaseUser.delete();
      }

      // 2. Bersihkan seluruh profil/dompet lokal di SQLite & cache PIN di SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final allLocalIds = vm.accounts.map((a) => a.id).whereType<int>().toList();

      for (final id in allLocalIds) {
        await prefs.remove('pin_account_$id');
      }

      await vm.resetAllLocalAccounts();

      await FirebaseAuth.instance.signOut();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun berhasil dihapus permanen. Anda dapat mendaftar ulang kapan saja.'),
        ),
      );
      Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String msg = 'Gagal menghapus akun: ${e.message ?? e.code}';
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        msg = 'Kata sandi salah. Akun batal dihapus.';
      } else if (e.code == 'requires-recent-login') {
        msg = 'Sesi terlalu lama. Silakan keluar lalu masuk kembali sebelum menghapus akun.';
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terjadi kesalahan: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AccountViewModel>();
    final active = vm.activeAccount;
    final firebaseEmail = FirebaseAuth.instance.currentUser?.email;
    _syncFormWithAccount(active);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil & Dompet'),
        actions: [
          IconButton(
            onPressed: _showCreateAccountDialog,
            icon: const Icon(Icons.add),
            tooltip: 'Tambah Dompet',
          ),
        ],
      ),
      body: LoadingOverlay(
        isLoading: _isSaving || vm.accountsState.isLoading,
        child: active == null
            ? const Center(child: Text('Dompet belum tersedia.'))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (firebaseEmail != null) ...[
                            Row(
                              children: [
                                const Icon(Icons.verified_user, size: 16, color: Color(0xFF0F6E66)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Akun Terhubung: $firebaseEmail',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0F6E66),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                          ],
                          const Text('Saldo Dompet Aktif'),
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
                            labelText: 'Nama Dompet / Profil',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Nama wajib diisi'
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
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      'Daftar Dompet (${vm.accounts.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Menghapus dompet hanya menghapus data dompet lokal tanpa menghapus akun login Anda.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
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
                        trailing: (vm.accounts.length <= 1 || item.isActive)
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.orange),
                                tooltip: 'Hapus Dompet Ini',
                                onPressed: () async {
                                  if (item.id == null) return;
                                  final confirm = await showConfirmDialog(
                                    context,
                                    title: 'Hapus Dompet Lokal',
                                    message:
                                        'Hapus dompet "${item.name}" beserta riwayat transaksinya? Akun login email Anda tetap aktif.',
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
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Dompet "${item.name}" berhasil dihapus.')),
                                    );
                                  }
                                },
                              ),
                      ),
                  ],
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 12),
                  // Pilihan 1: Keluar Sesi (Akun tetap ada)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                        if (!context.mounted) return;
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.login,
                          (route) => false,
                        );
                      },
                      icon: const Icon(Icons.logout),
                      label: const Text('Keluar / Ganti Akun'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Pilihan 2: Hapus Akun Permanen (Hapus Firebase Auth + Data Lokal)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _handleDeletePermanentAccount(vm),
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      label: const Text(
                        'Hapus Akun Permanen',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.red.shade300),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}