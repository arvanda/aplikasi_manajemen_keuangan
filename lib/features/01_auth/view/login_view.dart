import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/routes.dart';
import '../../../shared/widgets/error_banner_widget.dart';
import '../data/account_model.dart';
import '../viewmodel/account_viewmodel.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _localError;

  static const Color _tealPrimary = Color(0xFF0F6E66);
  static const Color _inputFill = Color(0xFFF1F3F5);

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _hashPin(String rawPin) {
    return sha256.convert(utf8.encode(rawPin.trim())).toString();
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'invalid-credential':
        return 'Email atau kata sandi salah, atau akun belum terdaftar.';
      case 'wrong-password':
        return 'Kata sandi yang Anda masukkan salah.';
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan gagal. Coba lagi beberapa saat lagi.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Periksa jaringan Anda.';
      default:
        return 'Gagal masuk: ${e.message ?? e.code}';
    }
  }

  Future<void> _handleLogin(AccountViewModel vm) async {
    final identifier = _identifierController.text.trim();
    final passwordPin = _passwordController.text.trim();

    if (identifier.isEmpty) {
      setState(() => _localError = 'Email atau nama pengguna wajib diisi.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _localError = null;
    });

    try {
      // JALUR 1: Login Real via Firebase Auth (jika input adalah email dan Firebase aktif)
      if (identifier.contains('@') && Firebase.apps.isNotEmpty) {
        if (passwordPin.isEmpty) {
          setState(() => _localError = 'Kata sandi wajib diisi untuk login email.');
          return;
        }

        final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: identifier,
          password: passwordPin,
        );

        final firebaseUser = credential.user;
        final userEmail = firebaseUser?.email ?? identifier;

        // Cari atau buat profil lokal SQLite yang sesuai dengan email Firebase
        AccountModel? matchedAccount;
        for (final acc in vm.accounts) {
          if ((acc.email ?? '').toLowerCase() == userEmail.toLowerCase()) {
            matchedAccount = acc;
            break;
          }
        }

        if (matchedAccount != null && matchedAccount.id != null) {
          await vm.switchActiveAccount(matchedAccount.id!);
        } else {
          final fallbackName = (firebaseUser?.displayName?.trim().isNotEmpty ?? false)
              ? firebaseUser!.displayName!.trim()
              : userEmail.split('@').first;

          final created = await vm.createAccount(
            name: fallbackName,
            email: userEmail,
            initialBalance: 0.0,
            setAsActive: true,
          );
          if (!created) {
            setState(() => _localError = vm.actionError ?? 'Gagal menyinkronkan profil lokal.');
            return;
          }
        }

        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
        return;
      }

      // JALUR 2: Fallback akun lokal lama (tanpa '@') di SQLite
      AccountModel? matchedLocal;
      for (final acc in vm.accounts) {
        if (acc.name.toLowerCase() == identifier.toLowerCase() ||
            (acc.email ?? '').toLowerCase() == identifier.toLowerCase()) {
          matchedLocal = acc;
          break;
        }
      }

      if (matchedLocal == null || matchedLocal.id == null) {
        setState(() => _localError = 'Akun tidak ditemukan. Gunakan email terdaftar atau daftar baru.');
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final savedHashedPin = prefs.getString('pin_account_${matchedLocal.id}');
      if (savedHashedPin != null) {
        if (passwordPin.isEmpty || _hashPin(passwordPin) != savedHashedPin) {
          setState(() => _localError = 'Kata sandi atau PIN salah.');
          return;
        }
      }

      final switched = await vm.switchActiveAccount(matchedLocal.id!);
      if (!switched) {
        setState(() => _localError = vm.actionError ?? 'Gagal masuk ke profil.');
        return;
      }

      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _localError = _mapFirebaseAuthError(e));
    } catch (e) {
      setState(() => _localError = 'Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleForgotPassword() async {
    final emailCtrl = TextEditingController(
      text: _identifierController.text.contains('@') ? _identifierController.text.trim() : '',
    );

    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Kata Sandi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan email terdaftar untuk menerima tautan pengaturan ulang kata sandi.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                hintText: 'nama@email.com',
              ),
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
            style: FilledButton.styleFrom(backgroundColor: _tealPrimary),
            child: const Text('Kirim Link'),
          ),
        ],
      ),
    );

    final targetEmail = emailCtrl.text.trim();
    

    if (send != true || targetEmail.isEmpty || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _localError = null;
    });

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: targetEmail);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Link reset kata sandi telah dikirim ke $targetEmail.')),
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _localError = _mapFirebaseAuthError(e));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleQuickLogin(AccountViewModel vm, AccountModel localAccount) async {
    if (localAccount.id == null) return;
    setState(() {
      _isSubmitting = true;
      _localError = null;
    });

    try {
      final switched = await vm.switchActiveAccount(localAccount.id!);
      if (switched && mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
      } else {
        setState(() => _localError = vm.actionError ?? 'Gagal memuat profil lokal.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AccountViewModel>();
    final localProfile = vm.activeAccount ?? (vm.accounts.isNotEmpty ? vm.accounts.first : null);
    final isLoading = vm.accountsState.isLoading || _isSubmitting;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 720) {
                return Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 920, maxHeight: 580),
                    margin: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      children: [
                        Expanded(flex: 5, child: _buildDesktopLeftBrand()),
                        Expanded(
                          flex: 6,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                            child: _buildFormContent(
                              isDesktop: true,
                              vm: vm,
                              localProfile: localProfile,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                        child: Column(
                          children: [
                            _buildMobileHeader(),
                            const SizedBox(height: 28),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.grey.shade200),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: _buildFormContent(
                                isDesktop: false,
                                vm: vm,
                                localProfile: localProfile,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildOfflineFooter(),
                  ],
                ),
              );
            },
          ),
          if (isLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.25),
              child: const Center(
                child: CircularProgressIndicator(color: _tealPrimary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileHeader() {
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(color: _tealPrimary, shape: BoxShape.circle),
          child: const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 24),
        ),
        const SizedBox(height: 14),
        const Text(
          'Masuk ke KasKu',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1F)),
        ),
        const SizedBox(height: 6),
        Text(
          'Catat pemasukan dan pengeluaran harianmu\ndengan aman.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildDesktopLeftBrand() {
    return Container(
      color: _tealPrimary,
      padding: const EdgeInsets.all(36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              const Text(
                'KasKu',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Spacer(),
          const Text(
            'Kelola kas pribadi\ntanpa ribet.',
            style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold, height: 1.25),
          ),
          const SizedBox(height: 14),
          Text(
            'Autentikasi akun real dengan penyimpanan SQLite lokal yang cepat dan aman.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13.5, height: 1.5),
          ),
          const Spacer(),
          Row(
            children: [
              Icon(Icons.verified_user_outlined, color: Colors.white.withValues(alpha: 0.85), size: 16),
              const SizedBox(width: 8),
              Text(
                'Firebase Auth • SQLite Lokal',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormContent({
    required bool isDesktop,
    required AccountViewModel vm,
    required AccountModel? localProfile,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isDesktop) ...[
          const Text(
            'Masuk ke KasKu',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1F)),
          ),
          const SizedBox(height: 4),
          Text(
            'Masuk dengan email terdaftar atau lanjutkan memakai profil lokal.',
            style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
        ],
        if (_localError != null) ...[
          ErrorBannerWidget(message: _localError!),
          const SizedBox(height: 16),
        ],
        const Text(
          'Email atau Nama Pengguna',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF343A40)),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _identifierController,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            hintText: 'nama@email.com',
            filled: true,
            fillColor: _inputFill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Kata Sandi',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF343A40)),
            ),
            GestureDetector(
              onTap: _isSubmitting ? null : _handleForgotPassword,
              child: const Text(
                'Lupa Kata Sandi?',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _tealPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            hintText: '••••••',
            filled: true,
            fillColor: _inputFill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: Colors.grey.shade700,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : () => _handleLogin(vm),
            style: ElevatedButton.styleFrom(
              backgroundColor: _tealPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Masuk', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
        if (localProfile != null) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('atau', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
              ),
              Expanded(child: Divider(color: Colors.grey.shade300)),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _isSubmitting ? null : () => _handleQuickLogin(vm, localProfile),
              icon: CircleAvatar(
                radius: 12,
                backgroundColor: _tealPrimary.withValues(alpha: 0.15),
                child: const Icon(Icons.person, size: 15, color: _tealPrimary),
              ),
              label: Text(
                'Lanjut sebagai Profil Lokal (${localProfile.name})',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF1A1D1F)),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: _inputFill,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Belum punya akun? ', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
            GestureDetector(
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.register),
              child: const Text(
                'Daftar Baru',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _tealPrimary),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOfflineFooter() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.verified_user_outlined, size: 15, color: Colors.grey.shade600),
          const SizedBox(width: 6),
          Text(
            'Firebase Auth Aktif • Data lokal tersimpan di perangkat',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}