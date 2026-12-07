import 'package:intl/intl.dart';

import '../error/app_exception.dart';

/// Utilitas tanggal dan periode bulan standar berformat `YYYY-MM`.
abstract final class DateFormatter {
  static final RegExp _periodRegex = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');
  static final DateFormat _shortDate = DateFormat('dd/MM/yyyy');
  static final DateFormat _mediumDate = DateFormat('dd MMM yyyy');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');

  static String formatShort(DateTime date) => _shortDate.format(date);

  static String formatMedium(DateTime date) => _mediumDate.format(date);

  /// Mengubah [DateTime] menjadi string periode `YYYY-MM` (contoh: `2026-12`).
  static String toPeriod(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    return '${date.year}-$month';
  }

  /// Memvalidasi format periode `YYYY-MM` dan mengembalikan `(year, month)`.
  static ({int year, int month}) parsePeriod(String period) {
    final trimmed = period.trim();
    if (!_periodRegex.hasMatch(trimmed)) {
      throw ValidationException(
        'Format periode harus YYYY-MM (contoh: 2026-12), diterima: "$period".',
      );
    }
    final parts = trimmed.split('-');
    return (year: int.parse(parts[0]), month: int.parse(parts[1]));
  }

  static String formatPeriodLabel(String period) {
    final parsed = parsePeriod(period);
    return _monthYear.format(DateTime(parsed.year, parsed.month));
  }

  /// Batas awal inklusif untuk periode `YYYY-MM` dalam waktu lokal.
  static DateTime startOfPeriod(String period) {
    final parsed = parsePeriod(period);
    return DateTime(parsed.year, parsed.month, 1);
  }

  /// Batas akhir eksklusif untuk periode `YYYY-MM` dalam waktu lokal.
  static DateTime endOfPeriodExclusive(String period) {
    final parsed = parsePeriod(period);
    return parsed.month == 12
        ? DateTime(parsed.year + 1, 1, 1)
        : DateTime(parsed.year, parsed.month + 1, 1);
  }
}
