/// Kelas validasi terpusat untuk semua input formulir di aplikasi.
///
/// Semua metode bersifat statis dan mengembalikan `String?`:
/// - `null`  → input valid
/// - `String` → pesan error dalam Bahasa Indonesia
///
/// Digunakan bersama `TextFormField.validator` dan juga dapat dipanggil
/// secara langsung dari logika bisnis.
class Validators {
  Validators._();

  // ---------------------------------------------------------------------------
  // Autentikasi
  // ---------------------------------------------------------------------------

  /// Memvalidasi format alamat email.
  ///
  /// Mengembalikan pesan error jika email kosong atau formatnya tidak valid.
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email tidak boleh kosong.';
    }
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  /// Memvalidasi kata sandi — minimal 8 karakter.
  ///
  /// Requirements 1.11: "Kata sandi minimal 8 karakter."
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi tidak boleh kosong.';
    }
    if (value.length < 8) {
      return 'Kata sandi minimal 8 karakter.';
    }
    return null;
  }

  /// Memvalidasi konfirmasi kata sandi.
  static String? validateConfirmPassword(String? value, String password) {
    final baseError = validatePassword(value);
    if (baseError != null) return baseError;
    if (value != password) {
      return 'Konfirmasi kata sandi tidak cocok.';
    }
    return null;
  }

  /// Memvalidasi nomor telepon Indonesia.
  ///
  /// Format yang diterima: `08xxxxxxxxxx` (10–13 digit, diawali `08`).
  ///
  /// Requirements 11.5: "Format nomor telepon tidak valid. Gunakan format: 08xxxxxxxxxx."
  static String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nomor telepon tidak boleh kosong.';
    }
    // Pola: diawali 08, diikuti 8–11 digit (total 10–13 karakter)
    final phoneRegex = RegExp(r'^08\d{8,11}$');
    if (!phoneRegex.hasMatch(value.trim())) {
      return 'Format nomor telepon tidak valid. Gunakan format: 08xxxxxxxxxx.';
    }
    return null;
  }

  /// Memvalidasi nama lengkap — tidak boleh kosong.
  static String? validateFullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama lengkap tidak boleh kosong.';
    }
    if (value.trim().length < 2) {
      return 'Nama lengkap minimal 2 karakter.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Foto profil
  // ---------------------------------------------------------------------------

  /// Memvalidasi ukuran file foto — maksimal 2 MB (2.097.152 bytes).
  ///
  /// Requirements 2.4: "Ukuran foto maksimal 2MB."
  static String? validatePhotoSize(int sizeInBytes) {
    const maxSizeBytes = 2 * 1024 * 1024; // 2 MB
    if (sizeInBytes > maxSizeBytes) {
      return 'Ukuran foto maksimal 2MB.';
    }
    return null;
  }

  /// Memvalidasi format/ekstensi file foto — hanya JPG atau PNG.
  ///
  /// Requirements 2.5: "Format foto harus JPG atau PNG."
  static String? validatePhotoFormat(String extension) {
    final ext = extension.toLowerCase().replaceAll('.', '');
    if (ext != 'jpg' && ext != 'jpeg' && ext != 'png') {
      return 'Format foto harus JPG atau PNG.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Tiket
  // ---------------------------------------------------------------------------

  /// Memvalidasi jumlah tiket yang dipilih — antara 1 dan 5.
  ///
  /// Requirements 4.6: "Maksimal 5 tiket per pemesanan."
  static String? validateTicketCount(int? count) {
    if (count == null) {
      return 'Jumlah tiket tidak boleh kosong.';
    }
    if (count < 1) {
      return 'Jumlah tiket minimal 1.';
    }
    if (count > 5) {
      return 'Maksimal 5 tiket per pemesanan.';
    }
    return null;
  }

  /// Memvalidasi harga tiket — tidak boleh negatif.
  ///
  /// Requirements 9.5: "Harga tiket tidak boleh negatif."
  static String? validateTicketPrice(double? price) {
    if (price == null) {
      return 'Harga tiket tidak boleh kosong.';
    }
    if (price < 0) {
      return 'Harga tiket tidak boleh negatif.';
    }
    return null;
  }

  /// Memvalidasi kuota tiket — minimal 1.
  ///
  /// Requirements 9.6: "Kuota tiket minimal 1."
  static String? validateTicketQuota(int? quota) {
    if (quota == null) {
      return 'Kuota tiket tidak boleh kosong.';
    }
    if (quota < 1) {
      return 'Kuota tiket minimal 1.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Umum
  // ---------------------------------------------------------------------------

  /// Memvalidasi bahwa field tidak kosong.
  static String? validateRequired(String? value, {String fieldName = 'Field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName tidak boleh kosong.';
    }
    return null;
  }
}
