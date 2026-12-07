import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

/// Utilitas untuk memformat dan mengurai nominal Rupiah.
abstract final class CurrencyFormatter {
  static String format(num amount, {int decimalDigits = 0}) {
    final formatter = NumberFormat.currency(
      locale: AppConstants.defaultLocale,
      symbol: '${AppConstants.defaultCurrencySymbol} ',
      decimalDigits: decimalDigits,
    );
    return formatter.format(amount);
  }

  static double? tryParse(String input) {
    final cleaned = input.trim();
    if (cleaned.isEmpty) return null;

    var normalized = cleaned.replaceAll(RegExp(r'[^0-9,.\-]'), '');
    if (normalized.isEmpty) return null;

    if (normalized.contains(',') && normalized.contains('.')) {
      normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
    } else if (normalized.contains(',')) {
      final parts = normalized.split(',');
      if (parts.length == 2 && parts[1].length <= 2) {
        normalized = '${parts[0]}.${parts[1]}';
      } else {
        normalized = normalized.replaceAll(',', '');
      }
    } else if (RegExp(r'^\-?\d{1,3}(\.\d{3})+$').hasMatch(normalized)) {
      normalized = normalized.replaceAll('.', '');
    }

    return double.tryParse(normalized);
  }
}
