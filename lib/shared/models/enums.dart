/// Enum untuk status pemesanan tiket
enum BookingStatus {
  menungguPembayaran,
  berhasil,
  dibatalkan,
  kadaluarsa,
  gagal,
  selesai,
}

/// Enum untuk status acara
enum EventStatus {
  akanDatang,
  berlangsung,
  selesai,
  dibatalkan,
}

/// Enum untuk status tiket
enum TicketStatus {
  aktif,
  sudahDigunakan,
  dibatalkan,
}

/// Enum untuk peran pengguna
enum UserRole {
  pengguna,
  penyelenggara,
  admin,
}

/// Enum untuk status kursi pada peta kursi
enum SeatStatus {
  tersedia,
  dipilih,
  terisi,
}

// ─── Extension helpers ────────────────────────────────────────────────────────

extension BookingStatusExtension on BookingStatus {
  String get value {
    switch (this) {
      case BookingStatus.menungguPembayaran:
        return 'menunggu_pembayaran';
      case BookingStatus.berhasil:
        return 'berhasil';
      case BookingStatus.dibatalkan:
        return 'dibatalkan';
      case BookingStatus.kadaluarsa:
        return 'kadaluarsa';
      case BookingStatus.gagal:
        return 'gagal';
      case BookingStatus.selesai:
        return 'selesai';
    }
  }

  static BookingStatus fromString(String value) {
    switch (value) {
      case 'menunggu_pembayaran':
        return BookingStatus.menungguPembayaran;
      case 'berhasil':
        return BookingStatus.berhasil;
      case 'dibatalkan':
        return BookingStatus.dibatalkan;
      case 'kadaluarsa':
        return BookingStatus.kadaluarsa;
      case 'gagal':
        return BookingStatus.gagal;
      case 'selesai':
        return BookingStatus.selesai;
      default:
        throw ArgumentError('Nilai BookingStatus tidak dikenal: $value');
    }
  }
}

extension EventStatusExtension on EventStatus {
  String get value {
    switch (this) {
      case EventStatus.akanDatang:
        return 'akan_datang';
      case EventStatus.berlangsung:
        return 'berlangsung';
      case EventStatus.selesai:
        return 'selesai';
      case EventStatus.dibatalkan:
        return 'dibatalkan';
    }
  }

  static EventStatus fromString(String value) {
    switch (value) {
      case 'akan_datang':
        return EventStatus.akanDatang;
      case 'berlangsung':
        return EventStatus.berlangsung;
      case 'selesai':
        return EventStatus.selesai;
      case 'dibatalkan':
        return EventStatus.dibatalkan;
      default:
        throw ArgumentError('Nilai EventStatus tidak dikenal: $value');
    }
  }
}

extension TicketStatusExtension on TicketStatus {
  String get value {
    switch (this) {
      case TicketStatus.aktif:
        return 'aktif';
      case TicketStatus.sudahDigunakan:
        return 'sudah_digunakan';
      case TicketStatus.dibatalkan:
        return 'dibatalkan';
    }
  }

  static TicketStatus fromString(String value) {
    switch (value) {
      case 'aktif':
        return TicketStatus.aktif;
      case 'sudah_digunakan':
        return TicketStatus.sudahDigunakan;
      case 'dibatalkan':
        return TicketStatus.dibatalkan;
      default:
        throw ArgumentError('Nilai TicketStatus tidak dikenal: $value');
    }
  }
}

extension UserRoleExtension on UserRole {
  String get value {
    switch (this) {
      case UserRole.pengguna:
        return 'pengguna';
      case UserRole.penyelenggara:
        return 'penyelenggara';
      case UserRole.admin:
        return 'admin';
    }
  }

  static UserRole fromString(String value) {
    switch (value) {
      case 'pengguna':
        return UserRole.pengguna;
      case 'penyelenggara':
        return UserRole.penyelenggara;
      case 'admin':
        return UserRole.admin;
      default:
        throw ArgumentError('Nilai UserRole tidak dikenal: $value');
    }
  }
}

extension SeatStatusExtension on SeatStatus {
  String get value {
    switch (this) {
      case SeatStatus.tersedia:
        return 'tersedia';
      case SeatStatus.dipilih:
        return 'dipilih';
      case SeatStatus.terisi:
        return 'terisi';
    }
  }

  static SeatStatus fromString(String value) {
    switch (value) {
      case 'tersedia':
        return SeatStatus.tersedia;
      case 'dipilih':
        return SeatStatus.dipilih;
      case 'terisi':
        return SeatStatus.terisi;
      default:
        throw ArgumentError('Nilai SeatStatus tidak dikenal: $value');
    }
  }
}
