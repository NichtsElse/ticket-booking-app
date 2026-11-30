/// Hierarki exception terpusat untuk aplikasi Pemesanan Tiket.
///
/// Semua exception yang dilempar oleh repository dan service layer
/// harus merupakan turunan dari [AppException], sehingga UI dapat
/// menanganinya secara konsisten.

// ---------------------------------------------------------------------------
// Base class
// ---------------------------------------------------------------------------

abstract class AppException implements Exception {
  const AppException(this.message, {this.code});

  /// Pesan error yang dapat ditampilkan kepada pengguna (Bahasa Indonesia).
  final String message;

  /// Kode error opsional untuk keperluan logging/debugging.
  final String? code;

  @override
  String toString() => 'AppException(code: $code, message: $message)';

  /// Mengekstrak pesan ramah pengguna dari objek error/exception apa pun.
  static String extractMessage(Object error) {
    if (error is AppException) return error.message;
    final raw = error.toString().trim();
    if (raw.startsWith('Exception: ')) {
      return raw.substring(11).trim();
    }
    final appExMatch =
        RegExp(r'^AppException\(code: [^,]*, message: (.*)\)$').firstMatch(raw);
    if (appExMatch != null && appExMatch.group(1) != null) {
      return appExMatch.group(1)!.trim();
    }
    if (raw.isEmpty) {
      return 'Terjadi kesalahan. Silakan coba lagi.';
    }
    return raw;
  }
}

// ---------------------------------------------------------------------------
// Authentication exceptions
// ---------------------------------------------------------------------------

/// Exception terkait proses autentikasi.
class AuthException extends AppException {
  const AuthException(super.message, {super.code});
}

/// Email sudah terdaftar di sistem.
///
/// Requirements 1.3: "Email sudah terdaftar. Silakan gunakan email lain
/// atau masuk dengan akun yang ada."
class EmailAlreadyInUseException extends AuthException {
  const EmailAlreadyInUseException()
      : super(
          'Email sudah terdaftar. Silakan gunakan email lain atau masuk dengan akun yang ada.',
          code: 'EMAIL_ALREADY_IN_USE',
        );
}

/// Kredensial login (email/kata sandi) tidak valid.
///
/// Requirements 1.6: "Email atau kata sandi tidak valid. Silakan coba lagi."
class InvalidCredentialsException extends AuthException {
  const InvalidCredentialsException()
      : super(
          'Email atau kata sandi tidak valid. Silakan coba lagi.',
          code: 'INVALID_CREDENTIALS',
        );
}

/// Pengguna belum memverifikasi email.
class EmailNotVerifiedException extends AuthException {
  const EmailNotVerifiedException()
      : super(
          'Email belum diverifikasi. Silakan cek kotak masuk email Anda.',
          code: 'EMAIL_NOT_VERIFIED',
        );
}

/// Akun dikunci sementara karena terlalu banyak percobaan masuk gagal.
///
/// Requirements 11.7: "Akun dikunci sementara selama 15 menit karena
/// terlalu banyak percobaan masuk gagal."
class AccountLockedException extends AuthException {
  const AccountLockedException()
      : super(
          'Akun dikunci sementara selama 15 menit karena terlalu banyak percobaan masuk gagal.',
          code: 'ACCOUNT_LOCKED',
        );
}

/// Kata sandi terlalu lemah.
class WeakPasswordException extends AuthException {
  const WeakPasswordException()
      : super(
          'Kata sandi terlalu lemah. Gunakan minimal 8 karakter.',
          code: 'WEAK_PASSWORD',
        );
}

// ---------------------------------------------------------------------------
// Validation exceptions
// ---------------------------------------------------------------------------

/// Exception terkait validasi input.
class ValidationException extends AppException {
  const ValidationException(super.message, {super.code});
}

class InvalidEmailException extends ValidationException {
  const InvalidEmailException()
      : super('Format email tidak valid.', code: 'INVALID_EMAIL');
}

class InvalidPhoneException extends ValidationException {
  const InvalidPhoneException()
      : super(
          'Format nomor telepon tidak valid. Gunakan format: 08xxxxxxxxxx.',
          code: 'INVALID_PHONE',
        );
}

class InvalidPhotoSizeException extends ValidationException {
  const InvalidPhotoSizeException()
      : super('Ukuran foto maksimal 2MB.', code: 'INVALID_PHOTO_SIZE');
}

class InvalidPhotoFormatException extends ValidationException {
  const InvalidPhotoFormatException()
      : super('Format foto harus JPG atau PNG.', code: 'INVALID_PHOTO_FORMAT');
}

class InvalidTicketCountException extends ValidationException {
  const InvalidTicketCountException()
      : super(
          'Maksimal 5 tiket per pemesanan.',
          code: 'INVALID_TICKET_COUNT',
        );
}

class InvalidTicketPriceException extends ValidationException {
  const InvalidTicketPriceException()
      : super(
          'Harga tiket tidak boleh negatif.',
          code: 'INVALID_TICKET_PRICE',
        );
}

class InvalidTicketQuotaException extends ValidationException {
  const InvalidTicketQuotaException()
      : super('Kuota tiket minimal 1.', code: 'INVALID_TICKET_QUOTA');
}

// ---------------------------------------------------------------------------
// Booking exceptions
// ---------------------------------------------------------------------------

/// Exception terkait proses pemesanan tiket.
class BookingException extends AppException {
  const BookingException(super.message, {super.code});
}

/// Tiket tidak tersedia dalam jumlah yang diminta (stok habis saat checkout).
class TicketUnavailableException extends BookingException {
  const TicketUnavailableException([String? detail])
      : super(
          detail ?? 'Tiket tidak tersedia dalam jumlah yang diminta.',
          code: 'TICKET_UNAVAILABLE',
        );
}

/// Waktu pemesanan (15 menit) telah habis.
///
/// Requirements 5.8: "Waktu pemesanan habis. Silakan ulangi proses pemesanan."
class BookingExpiredException extends BookingException {
  const BookingExpiredException()
      : super(
          'Waktu pemesanan habis. Silakan ulangi proses pemesanan.',
          code: 'BOOKING_EXPIRED',
        );
}

/// Pembatalan pemesanan tidak dapat dilakukan.
class BookingCancellationException extends BookingException {
  const BookingCancellationException([String? detail])
      : super(
          detail ?? 'Pemesanan tidak dapat dibatalkan.',
          code: 'BOOKING_CANCELLATION_FAILED',
        );
}

// ---------------------------------------------------------------------------
// Payment exceptions
// ---------------------------------------------------------------------------

/// Exception terkait proses pembayaran.
class PaymentException extends AppException {
  const PaymentException(super.message, {super.code});
}

/// Pembayaran gagal diproses.
///
/// Requirements 6.4: "Pembayaran gagal. Silakan coba lagi atau pilih
/// metode pembayaran lain."
class PaymentFailedException extends PaymentException {
  const PaymentFailedException()
      : super(
          'Pembayaran gagal. Silakan coba lagi atau pilih metode pembayaran lain.',
          code: 'PAYMENT_FAILED',
        );
}

/// Pembayaran timeout.
class PaymentTimeoutException extends PaymentException {
  const PaymentTimeoutException()
      : super(
          'Waktu pembayaran habis. Silakan ulangi proses pemesanan.',
          code: 'PAYMENT_TIMEOUT',
        );
}

// ---------------------------------------------------------------------------
// Network exceptions
// ---------------------------------------------------------------------------

/// Exception terkait konektivitas jaringan.
class NetworkException extends AppException {
  const NetworkException(super.message, {super.code});
}

/// Tidak ada koneksi internet.
///
/// Requirements 12.3: "Tidak ada koneksi internet. Beberapa fitur mungkin
/// tidak tersedia."
class NoInternetException extends NetworkException {
  const NoInternetException()
      : super(
          'Tidak ada koneksi internet. Beberapa fitur mungkin tidak tersedia.',
          code: 'NO_INTERNET',
        );
}

/// Server tidak dapat dijangkau atau mengembalikan error.
class ServerException extends NetworkException {
  const ServerException([String? detail])
      : super(
          detail ?? 'Terjadi kesalahan pada server. Silakan coba lagi.',
          code: 'SERVER_ERROR',
        );
}

// ---------------------------------------------------------------------------
// Permission exceptions
// ---------------------------------------------------------------------------

/// Exception terkait hak akses pengguna.
class PermissionException extends AppException {
  const PermissionException(super.message, {super.code});
}

/// Pengguna tidak memiliki izin untuk mengakses resource ini.
class UnauthorizedException extends PermissionException {
  const UnauthorizedException()
      : super(
          'Anda tidak memiliki izin untuk mengakses halaman ini.',
          code: 'UNAUTHORIZED',
        );
}
