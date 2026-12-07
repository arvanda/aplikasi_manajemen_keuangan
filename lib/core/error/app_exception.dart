/// Base exception untuk error terstruktur di lapisan data dan repository.
class AppException implements Exception {
  final String message;
  final Object? cause;

  const AppException(this.message, {this.cause});

  @override
  String toString() =>
      '$runtimeType: $message${cause != null ? ' ($cause)' : ''}';
}

/// Error saat mengakses atau memodifikasi database SQLite.
class AppDatabaseException extends AppException {
  const AppDatabaseException(super.message, {super.cause});
}

/// Error saat input tidak memenuhi aturan bisnis (misal nominal <= 0 atau format periode salah).
class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause});
}

/// Error saat data yang diminta tidak ditemukan di database.
class NotFoundException extends AppException {
  const NotFoundException(super.message, {super.cause});
}

/// Error saat menyimpan data yang melanggar aturan UNIQUE.
class DuplicateDataException extends AppException {
  const DuplicateDataException(super.message, {super.cause});
}
