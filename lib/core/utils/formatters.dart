import 'package:intl/intl.dart';

/// Utilitas pemformatan untuk tanggal dan mata uang dalam Bahasa Indonesia.
///
/// Semua metode bersifat statis dan dapat dipanggil langsung tanpa instansiasi.
///
/// Requirements: 13.5, 13.6
class AppFormatters {
  AppFormatters._();

  // ---------------------------------------------------------------------------
  // Format tanggal
  // ---------------------------------------------------------------------------

  /// Memformat [date] ke format Indonesia: "dd MMMM yyyy, HH:mm WIB".
  ///
  /// Menggunakan locale `id_ID` dari package `intl` sehingga nama bulan
  /// ditampilkan dalam Bahasa Indonesia (Januari, Februari, ..., Desember).
  ///
  /// Contoh: `formatDate(DateTime(2024, 8, 17, 20, 0))` → "17 Agustus 2024, 20:00 WIB"
  ///
  /// Catatan: Zona waktu yang ditampilkan selalu "WIB" (UTC+7). Jika aplikasi
  /// perlu mendukung WITA (UTC+8) atau WIT (UTC+9), gunakan [formatDateWithTimezone].
  ///
  /// **Validates: Requirements 13.5**
  static String formatDate(DateTime date) {
    final formatter = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
    return '${formatter.format(date)} WIB';
  }

  /// Memformat [date] ke format Indonesia dengan zona waktu yang ditentukan.
  ///
  /// [timezone] harus berupa salah satu dari: "WIB", "WITA", atau "WIT".
  /// Jika tidak ditentukan, default ke "WIB".
  ///
  /// Contoh: `formatDateWithTimezone(date, timezone: 'WITA')` → "17 Agustus 2024, 21:00 WITA"
  static String formatDateWithTimezone(
    DateTime date, {
    String timezone = 'WIB',
  }) {
    final formatter = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
    return '${formatter.format(date)} $timezone';
  }

  // ---------------------------------------------------------------------------
  // Format mata uang
  // ---------------------------------------------------------------------------

  /// Memformat [amount] ke format Rupiah Indonesia: "Rp X.XXX.XXX".
  ///
  /// Menggunakan `NumberFormat.currency` dengan locale `id_ID` dan simbol "Rp ".
  /// Pemisah ribuan menggunakan titik (.) sesuai konvensi Indonesia.
  ///
  /// Contoh: `formatCurrency(1500000)` → "Rp 1.500.000"
  /// Contoh: `formatCurrency(0)` → "Rp 0"
  ///
  /// **Validates: Requirements 13.6**
  static String formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  /// Memformat [amount] ke format Rupiah, mengembalikan "Gratis" jika harga 0.
  ///
  /// Berguna untuk menampilkan harga tiket gratis secara lebih ramah pengguna.
  static String formatCurrencyOrFree(double amount) {
    if (amount == 0) return 'Gratis';
    return formatCurrency(amount);
  }
}
