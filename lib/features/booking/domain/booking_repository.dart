import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';

/// Interface abstrak untuk operasi data pemesanan tiket.
///
/// Implementasi konkret: [FirestoreBookingRepository]
abstract class BookingRepository {
  /// Membuat pemesanan baru menggunakan Firestore transaction untuk mencegah overselling.
  ///
  /// Throws [TicketUnavailableException] jika stok tiket tidak mencukupi.
  /// Throws [NoInternetException] jika tidak ada koneksi internet.
  Future<BookingModel> createBooking(BookingModel booking);

  /// Memperbarui status pemesanan.
  ///
  /// Throws [ServerException] jika pemesanan tidak ditemukan.
  Future<void> updateBookingStatus(String bookingId, BookingStatus status);

  /// Mengambil semua pemesanan milik pengguna tertentu.
  ///
  /// Diurutkan berdasarkan `createdAt` secara descending.
  Future<List<BookingModel>> getUserBookings(String userId);

  /// Stream real-time untuk memantau perubahan status pemesanan.
  Stream<BookingModel> watchBooking(String bookingId);

  /// Membatalkan pemesanan dan melepas kunci stok tiket.
  ///
  /// Throws [BookingCancellationException] jika pemesanan tidak dapat dibatalkan.
  Future<void> cancelBooking(String bookingId);

  /// Konfirmasi pembayaran secara langsung (mode demo/debug).
  ///
  /// Mengubah status booking menjadi `berhasil`, memindahkan `reserved` ke `sold`,
  /// dan menghasilkan kode tiket.
  Future<void> confirmDemoPayment(String bookingId);
}
