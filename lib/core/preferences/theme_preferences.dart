import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../error/app_exception.dart';

/// Menyimpan preferensi tema aplikasi (`system`, `light`, `dark`) secara lokal.
class ThemePreferences {
  final Future<SharedPreferences> Function() _prefsProvider;

  ThemePreferences({SharedPreferences? sharedPreferences})
    : _prefsProvider = sharedPreferences != null
          ? (() async => sharedPreferences)
          : SharedPreferences.getInstance;

  Future<ThemeMode> getThemeMode() async {
    try {
      final prefs = await _prefsProvider();
      final value = prefs.getString(AppConstants.prefThemeMode);
      return switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (e) {
      throw AppException('Gagal membaca preferensi tema.', cause: e);
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    try {
      final prefs = await _prefsProvider();
      await prefs.setString(AppConstants.prefThemeMode, mode.name);
    } catch (e) {
      throw AppException('Gagal menyimpan preferensi tema.', cause: e);
    }
  }
}
