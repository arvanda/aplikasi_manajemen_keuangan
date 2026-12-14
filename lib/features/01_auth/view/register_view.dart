import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/routes.dart';
import '../../../shared/widgets/error_banner_widget.dart';
import '../viewmodel/account_viewmodel.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  String? _localError;

  static const Color _tealPrimary = Color(0xFF0F6E66);
  static const Color _inputFill = Color(0xFFF1F3F5);

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _hashPin(String rawPin) {
    return sha256.convert(utf8.encode(rawPin.trim())).toString();
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan masuk melalui halaman Login.';
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Periksa jaringan Anda.';
      case 'operation-not-allowed':
        return 'Metode login Email/Password belum diaktifkan di Firebase.';
      default:
        return 'Gagal mendaftar: ${e.message ?? e.code}';
    }
  }

  Future<void> _handleRegister(AccountViewModel vm) async {
    final name = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (name.isEmpty) {
      setState(() => _localError = 'Nama pengguna tidak boleh kosong.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _localError = 'Masukkan alamat email aktif yang valid.');
      return;
    }
    if (password.length < 6) {
      setState(() => _localError = 'Kata sandi minimal 6 karakter.');
      return;
    }
    if (password != confirmPassword) {
      setState(() => _localError = 'Konfirmasi kata sandi tidak cocok.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _localError = null;
    });

    try {
      // 1. Daftarkan akun ke Firebase Authentication (jika Firebase aktif)
      if (Firebase.apps.isNotEmpty) {
        final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        // Simpan displayName di Firebase & kirim email verifikasi ke inbox asli
        await credential.user?.updateDisplayName(name);
        await credential.user?.sendEmailVerification();
      }

      // 2. Buat atau sinkronkan profil lokal di SQLite (tanpa langsung diaktifkan)
      final existing = vm.accounts.where(
        (acc) => (acc.email ?? '').toLowerCase() == email.toLowerCase(),
      );

      int? localAccountId;
      if (existing.isNotEmpty && existing.first.id != null) {
        localAccountId = existing.first.id;
      } else {
        final created = await vm.createAccount(
          name: name,
          email: email,
          initialBalance: 0.0,
          setAsActive: false,
        );

        if (!created) {
          setState(() => _localError = vm.actionError ?? 'Gagal membuat profil lokal.');
          return;
        }

        final newlyCreated = vm.accounts.where(
          (acc) => (acc.email ?? '').toLowerCase() == email.toLowerCase(),
        );
        localAccountId = newlyCreated.isNotEmpty ? newlyCreated.first.id : null;
      }

      // Simpan hash kata sandi sebagai cadangan lokal
      if (localAccountId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pin_account_$localAccountId', _hashPin(password));
      }

      // 3. Logout sesi otomatis Firebase agar user login manual terlebih dahulu
      if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance.signOut();
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Registrasi berhasil! Link verifikasi dikirim ke $email. Silakan masuk.',
          ),
          duration: const Duration(seconds: 4),
        ),
      );

      // 4. Kembali ke halaman Login
      Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
    } on FirebaseAuthException catch (e) {
      setState(() => _localError = _mapFirebaseAuthError(e));
    } catch (e) {
      setState(() => _localError = 'Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AccountViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF1A1D1F),
      ),
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(color: _tealPrimary, shape: BoxShape.circle),
                        child: const Icon(Icons.person_add_alt_1_outlined, color: Colors.white, size: 24),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Daftar Akun KasKu',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1A1D1F)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Gunakan email aktif untuk autentikasi aman\ndan kelola keuanganmu di perangkat.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4),
                      ),
                      const SizedBox(height: 24),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_localError != null) ...[
                              ErrorBannerWidget(message: _localError!),
                              const SizedBox(height: 16),
                            ],
                            _buildLabel('Nama Pengguna *'),
                            TextField(
                              controller: _usernameController,
                              decoration: _inputDecoration('Contoh: Fatur'),
                            ),
                            const SizedBox(height: 14),
                            _buildLabel('Email Aktif *'),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: _inputDecoration('nama@email.com'),
                            ),
                            const SizedBox(height: 14),
                            _buildLabel('Kata Sandi *'),
                            TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: _inputDecoration('Minimal 6 karakter').copyWith(
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    color: Colors.grey.shade700,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _buildLabel('Konfirmasi Kata Sandi *'),
                            TextField(
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirm,
                              decoration: _inputDecoration('Ulangi kata sandi').copyWith(
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    color: Colors.grey.shade700,
                                  ),
                                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _isSubmitting ? null : () => _handleRegister(vm),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _tealPrimary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text(
                                  'Daftar & Mulai',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_isSubmitting)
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

  Widget _buildLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF343A40)),
        ),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: _inputFill,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );
}