/// Konstanta dasar aplikasi yang tidak bergantung pada skema database.
abstract final class AppConstants {
  static const String appName = 'Pencatat Keuangan Pribadi';
  static const String defaultCurrencySymbol = 'Rp';
  static const String defaultLocale = 'id_ID';
  static const String defaultAccountName = 'Dompet Utama';

  // Kunci SharedPreferences
  static const String prefThemeMode = 'theme_mode';
}
